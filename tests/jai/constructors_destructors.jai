#import "Basic";
sd :: #import,file "../../static_dynamic.jai";

order: [4] s32 #elsewhere "order";
order_count: s32 #elsewhere "order_count";
constructor_argc: s32 #elsewhere "constructor_argc";

#program_export "main"
main_c :: (argc: s32, argv: **u8) -> s32 #c_call {
    if sd.got.result.success == 0 {
      return 1;
    }
    if sd.shim_init() != .NONE {
      return 2;
    }
    push_context __jai_runtime_init(argc, argv).* {
        assert(order_count == 0);

        sd.run_init(argc, argv);
        assert(order_count == 1);
        assert(order[0] == 1);
        assert(constructor_argc == argc);

        sd.run_fini();
        assert(order_count == 2);
        assert(order[1] == 2);
    }
    return 0;
}
