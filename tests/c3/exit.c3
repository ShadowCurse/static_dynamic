module exit;
import sd, std::io;

fn CInt main_c(CInt argc, ZString* argv) @export("main")
{
    sd::init(argv);
    assert(sd::got.result.success != 0);
    assert(sd::shim_init() == ShimError.NONE);
    sd::run_init(argc, argv);

    io::printn("output must be flushed");
    return 3;
}
