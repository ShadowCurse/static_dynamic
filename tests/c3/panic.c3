module panic_test;
import sd;

fn CInt main_c(CInt argc, ZString* argv) @export("main")
{
    sd::init(argv);
    assert(sd::got.result.success != 0);
    assert(sd::shim_init() == ShimError.NONE);
    sd::run_init(argc, argv);

    unreachable("panic on purpose, the message has to name this file");
}
