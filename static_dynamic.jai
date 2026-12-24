//- shim -----------------------------------------------------------------------------------------------------
Shim_Error :: enum u32 {
    NONE            :: 0;
    MISSING_IMPORTS :: 1;
}

// Configures shim trampolines. Should be called at the beginning of `main`.
// If it returns `.MISSING_IMPORTS` you can check what symbols could not be found with:
// ```jai
// names := shim_targets_names();
// for target, i: shim_targets() {
//     if names[i] && !target {
//         // handle missing symbol
//     }
// }
// ```
// `shim_targets` holds the function imports first and the data imports after them.
shim_init :: () -> Shim_Error #foreign "sd_shim_init";

// First entries of the arrays, see `shim_targets` and `shim_targets_names`.
shim_targets_first: *void #elsewhere "sd_shim_targets";
shim_targets_names_first: *u8 #elsewhere "sd_shim_targets_names";
shim_targets_count: u32 #elsewhere "sd_shim_targets_count";

shim_targets :: () -> [] *void #no_context {
    result: [] *void = ---;
    result.data = *shim_targets_first;
    result.count = shim_targets_count;
    return result;
}

shim_targets_names :: () -> [] *u8 #no_context {
    result: [] *u8 = ---;
    result.data = *shim_targets_names_first;
    result.count = shim_targets_count;
    return result;
}

//- static_dynamic -------------------------------------------------------------------------------------------
RTLD_LAZY   :: 0x0001;
RTLD_NOW    :: 0x0002;
RTLD_GLOBAL :: 0x0100;

Dlopen_Fn  :: #type (path: *u8, flags: s32) -> *void #c_call;
Dlsym_Fn   :: #type (handle: *void, symbol: *u8) -> *void #c_call;
Dlclose_Fn :: #type (handle: *void) -> s32 #c_call;
Dlerror_Fn :: #type () -> *u8 #c_call;
Error :: enum u32 {
    NONE                      :: 0;
    TOO_MANY_PHDRS            :: 1;
    NO_BOUNCE_BINARY          :: 2;
    CANNOT_READ_BOUNCE_BINARY :: 3;
    LINKER_PATH_TOO_LONG      :: 4;
    NO_LINKER_PATH            :: 5;
    NO_LINKER                 :: 6;
    CANNOT_LOAD_LINKER        :: 7;
    CANNOT_INIT_TLS           :: 8;
}
Got :: struct {
    union {
        fns: struct {
            dlopen:  Dlopen_Fn;
            dlsym:   Dlsym_Fn;
            dlclose: Dlclose_Fn;
            dlerror: Dlerror_Fn;
        }
        result: struct {
            success:   u64;
            error:     Error;
            _padding1: u64;
            _padding2: u64;
        }
    }
}

got: Got #elsewhere "sd_got";

// Runs `.preinit_array`/`.init_array` constructors of the program. Since the binary is technically
// static, there is no-one else to run them: libc only does it for truly dynamic binaries.
// Call it once after you checked the `got.result.success` and, if the shim is used, after `shim_init`.
// Must be called only once.
run_init :: (argc: s32, argv: **u8) #foreign "sd_run_init";

// Runs destructors (`.fini_array`) of the program. Call it at the end of `main`, it is not called
// on `exit`. Must be called only once.
run_fini :: () #foreign "sd_run_fini";

// Just calls `__jai_runtime_init`. Provided for consistency with other bindings.
// Check the `__system_entry_point` in the `modules/Runtime_Support.jai` to see how original module works.
// Usage:
// ```jai
// push_context sd.init(argc, argv).* { ... }
// ```
// Should be called at the beginning of `main`, but after `shim_init` if it is used. Must be called only once.
init :: (argc: s32, argv: **u8) -> *#Context #c_call {
    return __jai_runtime_init(argc, argv);
}
