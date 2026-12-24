#import "Basic";
sd :: #import,file "../../static_dynamic.jai";

#program_export "main"
main_c :: (argc: s32, argv: **u8) -> s32 #c_call {
    if sd.got.result.success == 0 {
      return 1;
    }
    if sd.shim_init() != .NONE {
      return 2;
    }
    push_context __jai_runtime_init(argc, argv).* {
        assert(false, "panic on purpose, the message has to name this file");
    }
    return 0;
}
