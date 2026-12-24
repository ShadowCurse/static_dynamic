module constructors_destructors;
import sd, std::io;

extern int[3] order @cname("order");
extern int order_count @cname("order_count");
extern int constructor_argc @cname("constructor_argc");

fn void record(int id)
{
    order[order_count] = id;
    order_count += 1;
}

fn void c3_init() @init
{
    record(2);
}

// C3 registers it with `atexit` from a constructor, so it runs in libc `exit` after `main` returns.
fn void c3_finalizer() @finalizer
{
    io::printn("finalizer ran");
}

fn CInt main_c(CInt argc, ZString* argv) @export("main")
{
    sd::init(argv);
    assert(sd::got.result.success != 0);
    assert(sd::shim_init() == ShimError.NONE);
    // Nothing else runs them.
    assert(order_count == 0);

    // C constructors and `@init` functions are in the same `.init_array`, ordered by the link order.
    sd::run_init(argc, argv);
    assert(order_count == 2);
    assert(order[0] + order[1] == 1 + 2);
    assert(constructor_argc == argc);

    sd::run_fini();
    assert(order_count == 3);
    assert(order[2] == 3);
    return 0;
}
