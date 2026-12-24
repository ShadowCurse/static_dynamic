#import "Basic";
sd :: #import,file "../../static_dynamic.jai";

// Per-thread state, like thread locals in other languages.
#add_context fallback_value: s64 = 5;

#program_export "main"
main_c :: (argc: s32, argv: **u8) -> s32 #c_call {
    push_context __jai_runtime_init(argc, argv).* {
        assert(sd.got.result.success == 0);
        assert(sd.got.result.error == .NO_BOUNCE_BINARY);

        assert(context.fallback_value == 5);
        context.fallback_value += 65;
        assert(context.fallback_value == 70);
        assert(context.temporary_storage != null);
        assert(get_command_line_arguments().count == argc);
    }
    return 0;
}
