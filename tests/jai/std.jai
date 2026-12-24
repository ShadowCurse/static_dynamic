#import "Basic";
#import "String";
#import "File";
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
        arguments := get_command_line_arguments();
        assert(arguments.count == argc);
        assert(arguments[0] == to_string(argv[0]));

        values: [..] int;
        defer array_free(values);
        for 0..999 array_add(*values, it);
        assert(values[999] == 999);

        // The temporary storage was set up by `__jai_runtime_init`.
        text := tprint("% %", 42, "temp");
        assert(text == "42 temp");
        reset_temporary_storage();

        parts := split("a,b,c", ",");
        defer array_free(parts);
        assert(parts.count == 3);
        joined := join(..parts, "-");
        defer free(joined);
        assert(joined == "a-b-c");

        _, success := file_open("blah", log_errors = false);
        assert(!success);

        print("std works\n");
    }
    return 0;
}
