#!/usr/bin/env python3
#
# Generates a C file which satisfies external imports of static objects by
# forwarding them to the shared libraries loaded at runtime. This allows
# linking code which depends on libc without linking any libc into the binary.
#
# The way the machinery works is by introducing trampolines for functions (almost like PLT table)
# and utilizing GOT for data imports.
#
# ## Function calls:
# The compilation steps produce a binary where the external library calls are directed
# at the SD_SHIM_FUNCTION_TRAMPOLINE functions:
#
#    app.c   =>  app.o           =>    shim.c                         => final binary
# malloc(...)  malloc undefined SD_SHIM_FUNCTION_TRAMPOLINE(malloc)  malloc -> SD_SHIM_FUNCTION_TRAMPOLINE(malloc)
#
# At runtime these trampolines just `jmp` directly to the address taken from `sd_shim_targets`:
#       `call` =>   trampoline     =>    real malloc
#    call malloc  jmp [rip + slot]   real malloc from libc
#
# Since it is just a `jump`, all arguments are preserved.
# The cost of doing this indirect jump might seem unnecessary, but this is exactly same mechanism
# used by dynamically linked binaries.
#
# This trick does not require any special compiler or linker flags since it does not rely on GOT entries
# being present.
#
# ## Data accesses
# Situation with external data is a bit more difficult. Compilers and linker really would prefer
# to make accesses to them as direct as possible + unlike function calls, these accesses are not
# trivial to re-direct.
#
# The general pattern here is:
#         app.c          =>    app.o                     =>  shim.c                 => final binary
#  #include <unistd.h>  mov rax, [rip + optind@GOTPCREL]   void* optind;            mov rax, [rip + 0x...]
#  int a = optind;                                      SD_SHIM_DATA_PROBE(optind)  mov eax, [rax]
#
# At runtime access to `optind` will go through same indirect pattern:
#        `access`     =>    read GOT entry        => read actual value
#    int a = optind;        mov rax, [rip + slot]     mov eax, [rax]
#
# Everything here relies on the fact that the GOT entry for the symbol is present. For that the code
# needs to be compiled with:
# - `-fPIC`: this creates GOT table in the first place.
# - on x86_64 additional `-Wa,-mrelax-relocations=no` flag is needed.
# - the linker needs to be given the `-Wl,--no-relax` flag.
#
# This `relax` in both x86_64 and linker flags refers to the ability of compilers and linkers
# to convert this jumping exercise we rely on into direct reads/writes to the external data.
# If relaxation happens, code will assume that `void* optind` (from the example) IS the actual `optind`
# value and will read from it. As you can imagine this is incorrect since this pointer is just 8 zeroed bytes
# never touched by anything at any point in time.
#
# [NOTE]
# These compiler/linker flags are ONLY needed if object files need to access external data.
# If there are no external data access you don't need to use them.
# To check if external data is present, check the output shim file for lines from `DATA_TEMPLATE`
# and `DATA_INIT_TEMPLATE` from below.
#
# ## RELRO
# When GOT table is created, the static linker adds PT_GNU_RELRO phdr to tell the dynamic linker to
# make the GOT table read-only after it has patched it. In our case we are the linker and we are
# doing the patching, so it is important that the dynamic linker does not mess with it. This is
# why `static_dynamic.h` removes this phdr.
#
# Usage: gen_shim.py -o static_dynamic_shim.c app.o libfoo.a -d static_dynamic.o

import argparse
import os
import string
import subprocess
import sys

# Provided by the linker, not by libc.
LINKER_SYMBOLS = {"_GLOBAL_OFFSET_TABLE_"}

# Defined by the generated shim, applications use them.
SHIM_SYMBOLS = {"sd_shim_init", "sd_shim_targets", "sd_shim_targets_names", "sd_shim_targets_count"}

# Functions glibc does not export from `libc.so.6` (they live in `libc_nonshared.a`), so they are
# implemented locally on top of exported ones.
LOCAL = {
    "atexit": (
        "__cxa_atexit",
        "int atexit(void (*function)(void)) {\n"
        "  typedef int (*cxa_atexit_fn)(void (*)(void*), void*, void*);\n"
        "  return ((cxa_atexit_fn)sd_shim_targets[SD_SHIM___cxa_atexit])((void (*)(void*))function, 0, 0);\n"
        "}\n",
    ),
}

# Compilers emit calls to these on their own (struct copies, zeroing), including in static_dynamic.h
# stage1 which runs before any libc is loaded (clang/zig at -O0). Their slots start out pointing to
# these, so they work before `sd_shim_init`.
FALLBACKS = {
    "memcpy": """
void* sd_shim_fallback_memcpy(void* target, const void* source, unsigned long size) {
  char*       t = target;
  const char* s = source;
  for (unsigned long i = 0; i < size; i += 1) t[i] = s[i];
  return target;
}""",
    "memmove": """
void* sd_shim_fallback_memmove(void* target, const void* source, unsigned long size) {
  char*       t = target;
  const char* s = source;
  if (t < s) {
    for (unsigned long i = 0; i < size; i += 1) t[i] = s[i];
  } else {
    for (unsigned long i = size; 0 < i; i -= 1) t[i - 1] = s[i - 1];
  }
  return target;
}""",
    "memset": """
void* sd_shim_fallback_memset(void* target, int value, unsigned long size) {
  char* t = target;
  for (unsigned long i = 0; i < size; i += 1) t[i] = (char)value;
  return target;
}""",
    "memcmp": """
int sd_shim_fallback_memcmp(const void* a, const void* b, unsigned long size) {
  const unsigned char* x = a;
  const unsigned char* y = b;
  for (unsigned long i = 0; i < size; i += 1) {
    if (x[i] != y[i]) return x[i] - y[i];
  }
  return 0;
}""",
}

# Always searched first, `-l` libraries are searched after them.
LIBRARIES_BASE = ["libc.so.6", "libm.so.6"]

# `index` of `SD_SHIM_FUNCTION_TRAMPOLINE` is a literal, since the slot offset is computed by the assembler.
SHIM_TEMPLATE = string.Template(r"""// Generated by gen_shim.py, do not edit.
// Generated with inputs: $inputs

#include "static_dynamic_shim.h"

extern struct {
  void* (*dlopen)(const char* path, int flags);
  void* (*dlsym)(void* handle, const char* symbol);
} sd_got;

#define SD_SHIM_RTLD_NOW    0x0002
#define SD_SHIM_RTLD_GLOBAL 0x0100

enum {
  ${enum_entries}
  SD_SHIM_TARGETS_COUNT,
};

#if defined(__clang__)
  #define SD_SHIM_NO_BUILTIN __attribute__((no_builtin))
#else
  #define SD_SHIM_NO_BUILTIN __attribute__((optimize("no-tree-loop-distribute-patterns")))
#endif

${fallback_functions}

__attribute__((used)) void* sd_shim_targets[SD_SHIM_TARGETS_COUNT] = {
  ${fallback_entries}
};

const char* const sd_shim_targets_names[SD_SHIM_TARGETS_COUNT] = {
  ${name_entries}
};

const unsigned sd_shim_targets_count = SD_SHIM_TARGETS_COUNT;

#if defined(__x86_64__)
  #define SD_SHIM_FUNCTION_TRAMPOLINE(name, index)            \
    __asm__(".text\n"                                         \
            ".globl " #name "\n"                              \
            ".type " #name ", @function\n"                    \
            #name ":\n"                                       \
            "  jmp *sd_shim_targets + 8 * " #index "(%rip)\n" \
            ".size " #name ", . - " #name "\n")
#elif defined(__aarch64__)
  #define SD_SHIM_FUNCTION_TRAMPOLINE(name, index)                        \
    __asm__(".text\n"                                                     \
            ".globl " #name "\n"                                          \
            ".type " #name ", %function\n"                                \
            #name ":\n"                                                   \
            "  adrp x16, sd_shim_targets + 8 * " #index "\n"              \
            "  ldr  x16, [x16, :lo12:sd_shim_targets + 8 * " #index "]\n" \
            "  br   x16\n"                                                \
            ".size " #name ", . - " #name "\n")
#else
  #error "Unsupported architecture"
#endif

${trampolines}
${local_functions}
${data_imports}

static void* sd_shim_lookup(void** libraries, int libraries_count, const char* name) {
  for (int i = 0; i < libraries_count; i += 1) {
    void* symbol = sd_got.dlsym(libraries[i], name);
    if (symbol) return symbol;
  }
  return 0;
}

sd_shim_error sd_shim_init(void) {
  static const char* const library_names[] = {
    ${library_entries}
  };
  void* libraries[${libraries_count}];
  int   libraries_count = 0;
  for (int i = 0; i < ${libraries_count}; i += 1) {
    void* library = sd_got.dlopen(library_names[i], SD_SHIM_RTLD_NOW | SD_SHIM_RTLD_GLOBAL);
    if (library) {
      libraries[libraries_count] = library;
      libraries_count += 1;
    }
  }

  sd_shim_error error = SD_SHIM_ERROR_NONE;
  for (int i = 0; i < SD_SHIM_TARGETS_COUNT; i += 1) {
    if (sd_shim_targets_names[i]) {
      sd_shim_targets[i] = sd_shim_lookup(libraries, libraries_count, sd_shim_targets_names[i]);
      if (!sd_shim_targets[i]) {
        error = SD_SHIM_ERROR_MISSING_IMPORTS;
      }
    }
  }
${data_init}
  return error;
}
""")

DATA_TEMPLATE = string.Template(r"""
${variables}

#if defined(__x86_64__)
  // Returns the GOT slot address. `lea` with `GOTPCREL` is never relaxed, so the slot always
  // exists, but it is only used by the code if the linker did not relax the code's GOT loads.
  #define SD_SHIM_DATA_PROBE(name)                          \
    __asm__(".pushsection .text\n"                          \
            ".balign 4\n"                                   \
            "sd_shim_probe_" #name ":\n"                    \
            "  leaq " #name "@GOTPCREL(%rip), %rax\n"       \
            "  ret\n"                                       \
            ".popsection\n")
#elif defined(__aarch64__)
  // Never executed. `sd_shim_get_got_slot` decodes the slot address from these instructions.
  // If the linker relaxes it the same way as the GOT loads of the code, the slot does not exist
  // and the `sd_shim_get_got_slot` will return 0.
  #define SD_SHIM_DATA_PROBE(name)                          \
    __asm__(".pushsection .text\n"                          \
            ".balign 4\n"                                   \
            "sd_shim_probe_" #name ":\n"                    \
            "  adrp x16, :got:" #name "\n"                  \
            "  ldr  x16, [x16, :got_lo12:" #name "]\n"      \
            ".popsection\n")
  // With newer toolchains (clang/zig cc to assemble, mold/lld/wild >= 0.11 to link) the probe can
  // return the GOT slot address like on x86_64, using a 32 bit offset to the slot
  // (`R_AARCH64_GOTPCREL32`). GNU as and GNU ld (2.46) don't support it. Like on x86_64, the slot
  // then always exists. `sd_shim_get_got_slot` then just calls the probe.
  // #define SD_SHIM_DATA_PROBE(name)
  //   __asm__(".pushsection .text\n"
  //           ".balign 4\n"
  //           "sd_shim_probe_" #name ":\n"
  //           "  adr   x0, 1f\n"
  //           "  ldrsw x1, [x0]\n"
  //           "  add   x0, x0, x1\n"
  //           "  ret\n"
  //           "1:\n"
  //           "  .word " #name "@GOTPCREL\n"
  //           ".popsection\n")
#endif

${probes}
static const unsigned char* const sd_shim_data_probes[] = {
  ${probe_entries}
};

static void** sd_shim_get_got_slot(const unsigned char* probe) {
#if defined(__x86_64__)
  return ((void** (*)(void))probe)();
#elif defined(__aarch64__)
  const unsigned* instructions = (const unsigned*)probe;
  // `adrp`, unless relaxed to `nop`/`adr`
  if ((instructions[0] & 0x9f000000u) != 0x90000000u) {
    return 0;
  }
  // 64 bit `ldr` with unsigned offset, unless relaxed to `add`
  if ((instructions[1] & 0xffc00000u) != 0xf9400000u) {
    return 0;
  }
  // `adrp` immediate is a signed 21 bit page offset split into `immhi:immlo`.
  long immediate = (long)((((instructions[0] >> 5) & 0x7ffff) << 2) | ((instructions[0] >> 29) & 3));
  immediate = (immediate << 43) >> 43;

  unsigned long page = ((unsigned long)probe & ~0xffful) + (unsigned long)(immediate << 12);

  // `ldr` offset is scaled by the 8 byte access size.
  return (void**)(page + ((instructions[1] >> 10) & 0xfff) * 8);

  // For the `R_AARCH64_GOTPCREL32` probe, same as on x86_64:
  // return ((void** (*)(void))probe)();
#endif
}
""")

DATA_INIT_TEMPLATE = string.Template(r"""
  {
    // Data imports come after the functions in `sd_shim_targets`.
    for (int i = 0; i < ${data_count}; i += 1) {
      void** symbol = sd_shim_targets[${functions_count} + i];
      if (symbol) {
        void** slot = sd_shim_get_got_slot(sd_shim_data_probes[i]);
        if (slot) {
          *slot = symbol;
        } else {
          sd_shim_targets[${functions_count} + i] = 0;
          error = SD_SHIM_ERROR_MISSING_IMPORTS;
        }
      }
    }
  }
""")


def shim_source(inputs, libraries, functions, data):
    assert 0 < len(libraries)
    assert 0 < len(functions)
    for name in data:
        assert name not in functions

    width = max(len(name) for name in functions + data)

    inputs = " ".join(os.path.basename(path) for path in inputs)
    enum_entries = "\n  ".join(f"SD_SHIM_{name}," for name in functions + data)
    fallback_functions = "\n".join(
        f"static SD_SHIM_NO_BUILTIN{FALLBACKS[name]}"
        for name in functions
        if name in FALLBACKS
    )
    fallback_entries = "\n  ".join(
        f"[SD_SHIM_{name}]{' ' * (width - len(name))} = (void*)sd_shim_fallback_{name},"
        for name in functions
        if name in FALLBACKS
    )
    name_entries = "\n  ".join(
        f'[SD_SHIM_{name}]{" " * (width - len(name))} = "{name}",'
        for name in functions + data
        if name not in LOCAL
    )
    trampolines = "".join(
        f"SD_SHIM_FUNCTION_TRAMPOLINE({name}, {' ' * (width - len(name))}{index});\n"
        for index, name in enumerate(functions)
        if name not in LOCAL
    )

    local_functions = "\n".join(LOCAL[name][1] for name in functions if name in LOCAL)
    if local_functions:
        local_functions = "// Local implementations\n" + local_functions

    library_entries = "\n    ".join(f'"{name}",' for name in libraries)
    libraries_count = len(libraries)

    data_imports = ""
    data_init = ""
    if data:
        data_imports = DATA_TEMPLATE.substitute(
            variables="".join(f"void* {name};\n" for name in data),
            probes="".join(
                f"SD_SHIM_DATA_PROBE({name});\nextern const unsigned char sd_shim_probe_{name}[];\n"
                for name in data
            ),
            probe_entries="\n  ".join(f"sd_shim_probe_{name}," for name in data),
        )
        data_init = DATA_INIT_TEMPLATE.substitute(data_count=len(data), functions_count=len(functions))

    return SHIM_TEMPLATE.substitute(
        inputs=inputs,
        enum_entries=enum_entries,
        fallback_functions=fallback_functions,
        fallback_entries=fallback_entries,
        name_entries=name_entries,
        trampolines=trampolines,
        local_functions=local_functions,
        data_imports=data_imports,
        library_entries=library_entries,
        libraries_count=libraries_count,
        data_init=data_init,
    )


def get_libgcc_compiler_rt_path():
    """
    Returns paths of the compiler runtime archives (gcc's libgcc.a and clang's
    compiler-rt) that exist. Compilers emit calls to their helpers (`__divti3`,
    `__muloti4`, ...) which are linked statically and are not in libc. Both are
    scanned since objects may come from either compiler (zig's compiler_rt uses
    the same names as clang's).
    """
    commands = [
        ["gcc", "-print-libgcc-file-name"],
        ["clang", "--rtlib=compiler-rt", "-print-libgcc-file-name"],
    ]
    paths = []
    for command in commands:
        try:
            result = subprocess.run(command, capture_output=True, text=True, check=False)
        except FileNotFoundError:
            continue
        path = result.stdout.strip()
        # Compilers print just the bare file name if they cannot find the archive.
        if result.returncode == 0 and os.path.isfile(path):
            paths.append(path)
    if not paths:
        print("gen_shim.py: warning: no libgcc/compiler-rt found, their helpers will be forwarded",
              file=sys.stderr)
    return paths

def get_data_symbols(libraries):
    """
    Returns names of data symbols exported by `libraries`. This is needed since
    an undefined symbol in an object has no type (aka it is unknown if it is a function or data).
    The libraries though define them correctly, so scan through them to obtain the info.
    Libraries are located through the linker, so the same search paths as for the final link
    are used.
    """
    data = set()
    functions = set()
    for library in libraries:
        result = subprocess.run(
            ["gcc", "-shared", "-nostdlib", "-o", os.devnull, "-Wl,--trace", f"-l:{library}"],
            capture_output=True, text=True, check=False,
        )
        if result.returncode != 0:
            sys.exit(f"gen_shim.py: error: cannot find {library}: {result.stderr.strip()}")
        # `--trace` prints the path of each file the linker loads.
        path = result.stdout.splitlines()[0]
        result = subprocess.run(
            ["nm", "-D", "-P", "--defined-only", path], capture_output=True, text=True, check=False
        )
        if result.returncode != 0:
            sys.exit(f"gen_shim.py: error: nm failed on {path}: {result.stderr.strip()}")
        # Lines look like: `name[@[@]version] kind value size`.
        for line in result.stdout.splitlines():
            fields = line.split()
            name = fields[0].split("@")[0]
            # The first library defining a name wins, like in `sd_shim_lookup`.
            if name in data or name in functions:
                continue
            # Objects: `B`ss, `D`ata, `R`ead-only, `V` weak, `u`nique. Everything else is code.
            if fields[1] in ("B", "D", "R", "V", "u"):
                data.add(name)
            else:
                functions.add(name)
    assert not data & functions
    return data

def get_symbols(undefined_paths, defined_paths):
    """
    `undefined_paths` - files which are scanned for undefined symbols
    `defined_paths` - files which are scanned for defined symbols
    """

    defined = set()
    undefined = set()
    for path in undefined_paths + defined_paths:
        result = subprocess.run(
            ["nm", "-P", "-A", path], capture_output=True, text=True, check=False
        )
        if result.returncode != 0:
            sys.exit(f"gen_shim.py: error: nm failed on {path}: {result.stderr.strip()}")
        # lines look like: file[member.o]: name kind [value size]
        for line in result.stdout.splitlines():
            fields = line.split()
            if len(fields) < 3:
                continue
            name = fields[1]
            kind = fields[2]
            if kind in ("U", "w", "v"):
                if path in undefined_paths:
                    undefined.add(name)
            elif kind.isupper():
                # Only global symbols, local ones (`t`, `d`, ...) can't satisfy an import.
                defined.add(name)
    return defined, undefined


def main():
    parser = argparse.ArgumentParser(
        description="Generate a C file forwarding libc imports of static code to libraries loaded "
        "through static_dynamic.h.",
    )
    parser.add_argument(
        "inputs",
        nargs="+",
        metavar="INPUT",
        help="objects/archives whose undefined symbols are forwarded",
    )
    parser.add_argument(
        "-o", "--output", required=True, metavar="FILE", help="generated C file"
    )
    parser.add_argument(
        "-d",
        "--defined",
        action="append",
        default=[],
        metavar="FILE",
        help="object/archive linked alongside, its symbols are not forwarded (e.g. static_dynamic.o)",
    )
    parser.add_argument(
        "-l",
        "--library",
        action="append",
        default=[],
        metavar="NAME",
        help=f"additional library to look imports up in, after {' '.join(LIBRARIES_BASE)}",
    )
    args = parser.parse_args()
    libraries = LIBRARIES_BASE + [
        name for name in args.library if name not in LIBRARIES_BASE
    ]

    undefined_paths = args.inputs

    defined_paths = args.defined
    defined_paths += get_libgcc_compiler_rt_path()

    defined, undefined = get_symbols(undefined_paths, defined_paths)
    imports = undefined - defined - LINKER_SYMBOLS - SHIM_SYMBOLS

    for name in LOCAL:
        if name in imports:
            imports.add(LOCAL[name][0])

    library_data = get_data_symbols(libraries)
    functions = sorted(name for name in imports if name not in library_data)
    data = sorted(name for name in imports if name in library_data)
    assert not set(functions) & set(data)
    assert not set(functions) & (LINKER_SYMBOLS | SHIM_SYMBOLS)
    # Slot tables can't be empty. Code with no libc function imports does not need a shim.
    if not functions:
        parser.error("no function imports to forward")

    with open(args.output, "w") as file:
        file.write(shim_source(args.inputs, libraries, functions, data))
    print(f"{args.output}: {len(functions)} functions, {len(data)} data")


if __name__ == "__main__":
    main()
