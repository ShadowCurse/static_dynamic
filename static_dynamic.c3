module sd;

//- shim -----------------------------------------------------------------------------------------------------
constdef ShimError : uint
{
    NONE            = 0,
    MISSING_IMPORTS = 1,
}

<*
 Configures shim trampolines. Should be called at the beginning of `main`.
 If it returns `MISSING_IMPORTS` you can check what symbols could not be found with:
 ```c3
 ZString[] names = sd::shim_targets_names();
 foreach (i, target : sd::shim_targets())
 {
     if (names[i] != null && target == null)
     {
         // handle missing symbol
     }
 }
 ```
 `shim_targets` holds the function imports first and the data imports after them.
*>
extern fn ShimError shim_init() @cname("sd_shim_init");

// First entries of the arrays, see `shim_targets` and `shim_targets_names`.
extern void* shim_targets_first @cname("sd_shim_targets");
extern ZString shim_targets_names_first @cname("sd_shim_targets_names");
extern uint shim_targets_count @cname("sd_shim_targets_count");

fn void*[] shim_targets() => (&shim_targets_first)[:shim_targets_count];
fn ZString[] shim_targets_names() => (&shim_targets_names_first)[:shim_targets_count];

//- static_dynamic -------------------------------------------------------------------------------------------
const CInt RTLD_LAZY = 0x0001;
const CInt RTLD_NOW = 0x0002;
const CInt RTLD_GLOBAL = 0x0100;

alias DlopenFn = fn void*(ZString path, CInt flags);
alias DlsymFn = fn void*(void* handle, ZString symbol);
alias DlcloseFn = fn CInt(void* handle);
alias DlerrorFn = fn ZString();
constdef Error : uint
{
    NONE                      = 0,
    TOO_MANY_PHDRS            = 1,
    NO_BOUNCE_BINARY          = 2,
    CANNOT_READ_BOUNCE_BINARY = 3,
    LINKER_PATH_TOO_LONG      = 4,
    NO_LINKER_PATH            = 5,
    NO_LINKER                 = 6,
    CANNOT_LOAD_LINKER        = 7,
    CANNOT_INIT_TLS           = 8,
}
union Got
{
    struct fns
    {
        DlopenFn dlopen;
        DlsymFn dlsym;
        DlcloseFn dlclose;
        DlerrorFn dlerror;
    }
    struct result
    {
        ulong success;
        Error error;
        ulong _padding1;
        ulong _padding2;
    }
}

extern Got got @cname("sd_got");

<*
 Runs `.preinit_array`/`.init_array` constructors of the program, which include `@init` functions.
 Since the binary is technically static, there is no-one else to run them: libc only does it for truly
 dynamic binaries.
 Call it once after you checked the `got.result.success` and, if the shim is used, after `shim_init`.
 Must be called only once.
*>
extern fn void run_init(CInt argc, ZString* argv) @cname("sd_run_init");

<*
 Runs destructors (`.fini_array`) of the program, which include `@finalizer` functions. Call it at the
 end of `main`, it is not called on `exit`. Must be called only once.
*>
extern fn void run_fini() @cname("sd_run_fini");

extern fn Error c_tls_init(ulong* sp) @cname("sd_c_tls_init") @private;

<*
 Sets up thread locals of the main thread if loading of the dynamic linker failed, since otherwise the
 dynamic linker does it. Should be called at the beginning of `main`. Must be called only once.
*>
fn void init(ZString* argv)
{
    if (got.result.success == 0)
    {
        // The initial stack pointer is right before `argv`.
        Error error = c_tls_init((ulong*)argv - 1);
        assert(error == Error.NONE);
    }
}
