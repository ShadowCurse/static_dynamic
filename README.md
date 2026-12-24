# Static dynamic

The one header library to allow statically linked binaries to get access to the
dynamic loading functionality.

> [!NOTE]
>
> Currently only x86_64 and aarch64 are supported

### static_dynamic.h

The trick for doing this is to make the application do part of the kernel job
and load the dynamic linker manually. This has the additional benefit of making
the application `libc` version independent. The path to the linker is found
using an assumption that on each Linux machine there is a dynamically linked
`/bin/sh` binary from which the system's linker path can be obtained. Assuming
this holds on all distributions, this also makes the application linker
independent.

For doing all of the preparatory work, the library needs some space to store
data required for the dynamic linker to launch properly. Trying to take as
little space as possible and be non-intrusive as possible, the library keeps
this data in a fixed minimal buffer in `.bss` (with default options it takes
~1.5K of space) and patches the auxiliary vector on the stack in place.

### gen_shim.py

Even if you can convert your application to only call `libc` through `dlsym`
obtained pointers, it might be impossible to do so for thirdparty libraries.
Also most languages assume dynamic linking by default and also rely on `libc`
to be there. For such cases pretending to be a kernel is not enough anymore. We
also need to pretend to be a linker (just a bit).

When an application or library wants to call `libc` (or other libs) it does
through some sort of `extern` call. When such binary is combined into an object
file it is possible to obtain a list of these external entries which will be
marked as `undefined` since when compiler was doing its job, it did not find
these symbols anywhere. It is a job of a linker to connect such undefined
entries to actual implementations in other object files. We can use this to our
advantage though: if we create an object file which does contain all external
functions other object files need, then the linker will connect them to our
object(`shim`) and we gain control over what should happen when external
functions or data is accessed.

The exact implementation is defined in [`gen_shim.py`](gen_shim.py) so take a
look there for more details.

> [!NOTE]
>
> There are some caveats with compiler and linker flags needed for external data
> to work.

## Usage

Take a look at `examples` and `tests` directories.

To build everything run:

```bash
$ bash ./build.sh
```

Resulting binaries will be in `build/examples/*`

## Options

### Bounce file

The bounce file can be overwritten by defining `SD_BOUNCE_BINARY` (default `/bin/sh`).

### Maximum number of PHDRs

This value can be overwritten by defining `SD_PHDRS_MAX` (default `16`).

### Maximum length of the linker path

This value can be overwritten by defining `SD_LINKER_PATH_MAX` (default `128`).

## Notes about languages

### C

#### Compilation flags

The loading of the dynamic linker happens before the `main` is called. For this
reason the library defines its own `_start` symbol from which the program
execution should start. For this to work, build must include compilation flags:
`-nostartfiles -fno-stack-protector`.

#### Usage with statically linked `musl`

It is not advisable to link `musl` in addition to using this library. The
reason for this is that `musl` (like `glibc`) needs to be initialized before it
can be properly used. This is usually done by calling `__libc_start_main`, but
since the program is initialized though the dynamic linker, the `musl`
initialization is never invoked. But that is not the whole issue. Both `musl`
and `glibc` want to set up `TLS` the way they need it, so calling
`__libc_start_main` after dynamic linker setup will break `glibc`, but without
it `musl` is in a broken state.

Fortunately, some `musl` functions (like `printf`) can still work as long as
they do not set `errno` (since `errno` is inside `TLS` block, but `glibc` and
`musl` put it at different offsets), or access uninitialized global variables
(for example `pthread_create` will fail because `libc.can_do_threads` will not
be set by `__init_tls` call).

> [!WARNING]
>
> In general it is better to avoid linking `musl` and just rely on raw syscalls
> or functions obtained from loaded `glibc`.

### Zig

#### About `sd.init`

Zig needs to have some initialization performed in order for `std` to work
properly. Usually Zig does it inside its `std.start` code, but since we skip
it, we need to do it ourselves. The `static_dynamic.zig` provides an `init`
function specifically for this purpose.

> [!NOTE]
>
> Even though `sd.init` makes Zig `std` functions work, there is a caveat when
> it comes to the `std.Thread.spawn`: it only creates `TLS` for the Zig usage,
> so using `libc` functions from these threads most likely will crash the
> program. Instead it is better to just load `pthread_create` and use that for
> new thread creation. This way new threads will be able to use both `std` and
> `libc` functions.


#### Usage with statically linked `musl`

Linking with `musl` does not work. Compiling with `link_libc = true` and
`-Dtarget=x86_64-linux-musl` creates a symbol collision since Zig links
`crt1.o` unconditionally which defines its own `_start`. Working around this
issue by compiling Zig code to object files and doing external linking will hit
same issues as the C version.

### Odin

#### Build flags

Odin code should built into an object file with `-build-mode:obj
-no-entry-point` and linked with the C flags from above. Odin reserves the
`main` link name, so the app should export its `main` as something else.
Examples use `odin_main`. Final link then needs `-Wl,--defsym=main=odin_main`.
Unless the app is built with `-no-crt`, the Odin runtime calls `libc`, so it
needs a shim generated by `gen_shim.py`.

#### About `sd.init`

Without an entry point Odin does not set up its runtime. The
`static_dynamic.odin` provides `init` and `deinit` which do what Odin's own
`main` does: set `os.args` and run `@(init)`/`@(fini)` procs. When the shim is
used, call `sd.init` after `sd.shim_init` and `sd.run_init`, since `@(init)`
procs can call `libc` and C code.

### C3

#### Build flags

C3 code is built into an object file with `c3c compile-only --no-entry
--single-module=yes` and linked with the C flags from above. The `main` C3
generates allocates `String[] args` before the shim can be initialized, so the
app defines the C `main` itself with `@export("main")`. The C3 stdlib calls
`libc` (even with `--link-libc=no` it calls `memmove`), so it always needs a
shim generated by `gen_shim.py`. The stdlib also reads `stdout`, `stderr` and
`environ`, which need `-Wl,--no-relax` (see `gen_shim.py`).

#### About `sd::init` and `sd::run_init`

`sd::init` only sets up thread locals of the main thread if loading of the
dynamic linker failed. The C3 runtime itself is initialized by `@init`
functions, which are regular constructors, so call `sd::run_init` after
`sd::shim_init`. `@finalizer` functions are registered with `atexit` by these
constructors, so they run in `libc` `exit` after `main` returns, not in
`sd::run_fini`.

### Jai

#### Build flags

Jai code is built into an object file by a metaprogram (see
`examples/jai/build.jai`) which sets `output_type = .OBJECT_FILE` and
`runtime_support_definitions = .ONLY_INIT`, and is linked with the C flags from
above. The `main` Jai generates sets up the runtime and calls the program's
`main` with no way to initialize the shim first, so the app defines the C
`main` itself with `#program_export "main"`. Even without `libc` calls Jai code
uses `memset`/`memmove`/`memcmp`, so it always needs a shim generated by
`gen_shim.py`. Symbols from `static_dynamic.h` are declared with `#foreign` and
`#elsewhere` without a library, so nothing is needed at compile time.

#### About `sd.init`

`sd.init` just calls `__jai_runtime_init` like it is done in the `modules/Runtime_Support.jai`.
Provided just to be consistent with other bindings.

### Testing

```bash
$ bash ./test.sh
# OR
$ bash ./build.sh tests
$ bash ./test.sh --no-build
```

Resulting binaries will be in `build/tests/*`

## Acknowledgements

- [Detour](https://github.com/graphitemaster/detour) - provided the base idea
  of how this whole machinery should work
