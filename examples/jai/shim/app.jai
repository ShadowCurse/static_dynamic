#import "Basic";
sd :: #import,file "../../../static_dynamic.jai";

lib_greet :: (name: *u8) #foreign "lib_greet";
lib_range :: (n: s32) -> *s32 #foreign "lib_range";
lib_sum   :: (values: *s32, n: s32) -> s32 #foreign "lib_sum";
lib_free  :: (values: *s32) #foreign "lib_free";

printf :: (format: *u8, args: ..Any) -> s32 #foreign "printf";
fflush :: (file: *void) -> s32 #foreign "fflush";

raw_write :: (fd: u64, text: string) #no_context {
    number: u64 = 1; // SYS_write
    data := cast(u64) text.data;
    count := cast(u64) text.count;
    #asm SYSCALL_SYSRET {
        number === a;
        fd     === di;
        data   === si;
        count  === d;
        syscall rcx: gpr === c, r11: gpr === 11, number, fd, data, count;
    }
}

#program_export "main"
main_c :: (argc: s32, argv: **u8) -> s32 #c_call {
    if sd.got.result.success == 0 {
        // No libc to call, so only raw syscalls work here.
        raw_write(2, "error during linker loading, aborting\n");
        return 1;
    }
    shim_error := sd.shim_init();
    push_context __jai_runtime_init(argc, argv).* {
        if shim_error != .NONE {
            names := sd.shim_targets_names();
            for target, i: sd.shim_targets() {
                if names[i] && !target {
                    print("missing % symbol\n", to_string(names[i]), to_standard_error = true);
                }
            }
            return 2;
        }
        sd.run_init(argc, argv);
        defer sd.run_fini();

        printf("libc printf\n");
        lib_greet("jai");
        values := lib_range(5);
        if !values return 3;
        sum := lib_sum(values, 5);
        lib_free(values);
        // libc `printf` is buffered, while `print` writes straight to the fd.
        fflush(null);

        print("print sum: %\n", sum);

        squares: [..] int;
        defer array_free(squares);
        for 1..5 array_add(*squares, it * it);
        print("jai allocator: %\n", squares);
        print("temporary storage: %\n", tprint("%-%", "a", "b"));
    }
    return 0;
}
