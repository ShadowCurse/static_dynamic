module linker;
import sd;

fn CInt main_c(CInt argc, ZString* argv) @export("main")
{
    sd::init(argv);

    assert(sd::got.result.success != 0);
    assert(sd::got.fns.dlopen != null);
    assert(sd::got.fns.dlsym != null);
    assert(sd::got.fns.dlclose != null);
    assert(sd::got.fns.dlerror != null);

    void* libc = sd::got.fns.dlopen("libc.so.6", sd::RTLD_NOW);
    assert(libc != null);
    assert(sd::got.fns.dlsym(libc, "printf") != null);

    assert(sd::got.fns.dlsym(libc, "blah") == null);
    ZString error = sd::got.fns.dlerror();
    assert(error != null && error[0] != 0);
    assert(sd::got.fns.dlerror() == null);

    assert(sd::got.fns.dlopen("blah.so", sd::RTLD_NOW) == null);
    assert(sd::got.fns.dlerror() != null);
    return 0;
}
