module std_test;
import sd, std::io, std::collections::list;

tlocal int tl = 5;
int initialized;

fn void set_initialized() @init
{
    initialized = 1;
}

fn CInt main_c(CInt argc, ZString* argv) @export("main")
{
    sd::init(argv);
    assert(sd::got.result.success != 0);
    assert(sd::shim_init() == ShimError.NONE);

    sd::run_init(argc, argv);
    defer sd::run_fini();

    assert(initialized == 1);

    assert(tl == 5);
    tl += 1;
    assert(tl == 6);

    // The heap allocator is backed by the forwarded `malloc`/`free`.
    List{int} values;
    defer values.free();
    for (int i = 0; i < 1000; i++) values.push(i);
    assert(values[999] == 999);

    // The temporary allocator lives in a thread local.
    @pool()
    {
        String text = string::tformat("%d %s", 42, "temp");
        assert(text == "42 temp");
    };

    String copy = "hello".copy(mem);
    defer free(copy);
    assert(copy == "hello");

    assert(@catch(file::open("blah", "rb")));

    io::printfn("std works with %s", argv[0]);
    return 0;
}
