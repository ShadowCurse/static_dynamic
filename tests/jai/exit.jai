sd :: #import,file "../../static_dynamic.jai";

// Jai's `print` writes straight to the fd, libc `puts` is buffered.
puts :: (text: *u8) -> s32 #foreign "puts";

#program_export "main"
main_c :: (argc: s32, argv: **u8) -> s32 #c_call {
    if sd.got.result.success == 0 {
      return 1;
    }
    if sd.shim_init() != .NONE {
      return 2;
    }

    puts("output must be flushed");
    return 3;
}
