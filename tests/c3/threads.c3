module threads;
import sd, libc, std::thread, std::atomic;

tlocal int tl;
Atomic{int} counter;

fn int body(void* arg)
{
    assert(tl == 0);
    tl = 100;

    char[16] buffer;
    libc::snprintf(&buffer, buffer.len, "%.3f", 2.5);
    assert(((ZString)&buffer).str_view() == "2.500");

    int[] values = mem::new_array(int, 64);
    free(values);

    counter.add(1);
    return 0;
}

fn CInt main_c(CInt argc, ZString* argv) @export("main")
{
    sd::init(argv);
    assert(sd::got.result.success != 0);
    assert(sd::shim_init() == ShimError.NONE);

    sd::run_init(argc, argv);
    defer sd::run_fini();

    tl = 7;
    Thread[4] threads;
    foreach (&t : threads) t.create(&body, null)!!;
    foreach (t : threads) t.join()!!;
    assert(counter.load() == threads.len);
    // The threads wrote into their own copies.
    assert(tl == 7);
    return 0;
}
