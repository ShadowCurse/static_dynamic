#import "Basic";
sd :: #import,file "../../static_dynamic.jai";

#program_export "main"
main_c :: (argc: s32, argv: **u8) -> s32 #c_call {
    if sd.shim_init() != .NONE {
      return 2;
    }
    push_context __jai_runtime_init(argc, argv).* {
        assert(sd.got.result.success != 0);
        assert(sd.got.fns.dlopen != null);
        assert(sd.got.fns.dlsym != null);
        assert(sd.got.fns.dlclose != null);
        assert(sd.got.fns.dlerror != null);

        libc := sd.got.fns.dlopen("libc.so.6", sd.RTLD_NOW);
        assert(libc != null);
        assert(sd.got.fns.dlsym(libc, "printf") != null);

        assert(sd.got.fns.dlsym(libc, "blah") == null);
        error := sd.got.fns.dlerror();
        assert(error != null && error[0] != 0);
        assert(sd.got.fns.dlerror() == null);

        assert(sd.got.fns.dlopen("blah.so", sd.RTLD_NOW) == null);
        assert(sd.got.fns.dlerror() != null);

        assert(get_command_line_arguments().count == argc);
    }
    return 0;
}
