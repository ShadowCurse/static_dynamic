module app;
import sd, std::io, std::collections::list, libc;

extern fn void lib_greet(ZString name);
extern fn CInt* lib_range(CInt n);
extern fn CInt lib_sum(CInt* values, CInt n);
extern fn void lib_free(CInt* values);

tlocal uint tl_counter;

fn CInt main_c(CInt argc, ZString* argv) @export("main")
{
    if (sd::got.result.success == 0)
    {
        Error error = sd::c_tls_init((ulong*)argv - 1);
        assert(error == Error.NONE);

        // No libc to call, so only raw syscalls work here.
        String message = "error during linker loading, aborting\n";
        @syscall(env::X86_64 ??? 1 : 64, 2, (uptr)message.ptr, message.len);
        return 1;
    }
    if (sd::shim_init() != ShimError.NONE)
    {
        ZString[] names = sd::shim_targets_names();
        foreach (i, target : sd::shim_targets())
        {
            if (names[i] != null && target == null) io::eprintfn("missing %s symbol", names[i]);
        }
        return 2;
    }
    sd::run_init(argc, argv);
    defer sd::run_fini();

    libc::printf("libc printf\n");
    lib_greet("c3");
    CInt* values = lib_range(5);
    if (values == null) return 3;
    CInt sum = lib_sum(values, 5);
    lib_free(values);

    io::printfn("io sum: %d", sum);

    // The heap allocator is backed by the forwarded `malloc`/`free`.
    List{int} squares;
    defer squares.free();
    for (int i = 1; i <= 5; i++) squares.push(i * i);
    io::printfn("c3 allocator: %s", squares);

    tl_counter += 1;
    io::printfn("thread local: %d", tl_counter);

    return 0;
}
