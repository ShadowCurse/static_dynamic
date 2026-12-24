package static_dynamic

import "base:runtime"

foreign import sd "system:static_dynamic"

//- shim -----------------------------------------------------------------------------------------------------
Shim_Error :: enum u32 {
    None            = 0,
    Missing_Imports = 1,
}

@(default_calling_convention = "c")
foreign sd {
    // Configures shim trampolines. Should be called at the beginning of `main`.
    // If it returns `.Missing_Imports` you can check what symbols could not be found with:
    // ```odin
    // names := sd.shim_targets_names()
    // for target, i in sd.shim_targets() {
    //     if names[i] != nil && target == nil {
    //         // handle missing symbol
    //     }
    // }
    // ```
    // `shim_targets` holds the function imports first and the data imports after them.
    @(link_name = "sd_shim_init")
    shim_init :: proc() -> Shim_Error ---

    // First entries of the arrays, see `shim_targets` and `shim_targets_names`.
    @(link_name = "sd_shim_targets")
    shim_targets_first: rawptr
    @(link_name = "sd_shim_targets_names")
    shim_targets_names_first: cstring
    @(link_name = "sd_shim_targets_count")
    shim_targets_count: u32
}

shim_targets :: proc "contextless" () -> []rawptr {
    return ([^]rawptr)(&shim_targets_first)[:shim_targets_count]
}

shim_targets_names :: proc "contextless" () -> []cstring {
    return ([^]cstring)(&shim_targets_names_first)[:shim_targets_count]
}

//- static_dynamic -------------------------------------------------------------------------------------------
RTLD_LAZY :: 0x0001
RTLD_NOW :: 0x0002
RTLD_GLOBAL :: 0x0100

dlopen_fn :: #type proc "c" (path: cstring, flags: i32) -> rawptr
dlsym_fn :: #type proc "c" (handle: rawptr, symbol: cstring) -> rawptr
dlclose_fn :: #type proc "c" (handle: rawptr) -> i32
dlerror_fn :: #type proc "c" () -> cstring
Error :: enum u32 {
    None                      = 0,
    Too_Many_Phdrs            = 1,
    No_Bounce_Binary          = 2,
    Cannot_Read_Bounce_Binary = 3,
    Linker_Path_Too_Long      = 4,
    No_Linker_Path            = 5,
    No_Linker                 = 6,
    Cannot_Load_Linker        = 7,
    Cannot_Init_Tls           = 8,
}
Got :: struct #raw_union {
    fns:    struct {
        dlopen:  dlopen_fn,
        dlsym:   dlsym_fn,
        dlclose: dlclose_fn,
        dlerror: dlerror_fn,
    },
    result: struct {
        success:   u64,
        error:     Error,
        _padding1: u64,
        _padding2: u64,
    },
}

@(default_calling_convention = "c")
foreign sd {
    @(link_name = "sd_got")
    got: Got

    // Runs `.preinit_array`/`.init_array` constructors of the program. Since the binary is
    // technically static, there is no-one else to run them: libc only does it for truly dynamic
    // binaries.
    // Call it once after you checked the `got.result.success` and, if the shim is used, after
    // `shim_init`. Must be called only once.
    @(link_name = "sd_run_init")
    run_init :: proc(argc: i32, argv: [^]cstring) ---

    // Runs destructors (`.fini_array`) of the program. Call it at the end of `main`, it is not
    // called on `exit`. Must be called only once.
    @(link_name = "sd_run_fini")
    run_fini :: proc() ---

    @(private)
    @(link_name = "sd_c_tls_init")
    c_tls_init :: proc(sp: ^u64) -> Error ---
}

// Does what Odin's own `main` does before the entry point, since `-no-entry-point` skips it: sets
// `runtime.args__` (`os.args`) and runs `@(init)` procs. If loading of the dynamic linker failed,
// it also sets up thread locals of the main thread. Should be called at the beginning of `main`,
// but after `shim_init` and `run_init` if they are used: `@(init)` procs can call libc and C code.
// Must be called only once.
init :: proc "contextless" (argc: i32, argv: [^]cstring) {
    if got.result.success == 0 {
        // The initial stack pointer is right before `argv`.
        error := c_tls_init((^u64)(uintptr(argv) - size_of(u64)))
        runtime.assert_contextless(error == .None)
    }
    runtime.args__ = argv[:argc]
    context = runtime.default_context()
    runtime._startup_runtime()
}

// Runs `@(fini)` procs. Call it at the end of `main` and before `run_fini`, it is not called on
// `exit`. Must be called only once.
deinit :: proc "contextless" () {
    context = runtime.default_context()
    runtime._cleanup_runtime()
}
