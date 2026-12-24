module fallback;
import sd;

tlocal int tl = 5;
tlocal ulong[8] tl_array;

fn CInt main_c(CInt argc, ZString* argv) @export("main")
{
    assert(sd::got.result.success == 0);
    assert(sd::got.result.error == Error.NO_BOUNCE_BINARY);

    // Sets up thread locals since the dynamic linker did not.
    Error error = sd::c_tls_init((ulong*)argv - 1);
    assert(error == Error.NONE);

    assert(tl == 5);
    foreach (value : tl_array) assert(value == 0);
    tl += 65;
    tl_array[3] = 0xbeef;
    assert(tl == 70);
    assert(tl_array[3] == 0xbeef);
    return 0;
}
