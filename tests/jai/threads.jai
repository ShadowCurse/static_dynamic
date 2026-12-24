#import "Basic";
#import "Thread";
#import "Atomics";
sd :: #import,file "../../static_dynamic.jai";

snprintf :: (buffer: *u8, size: u64, format: *u8, args: ..Any) -> s32 #foreign "snprintf";

counter: s64;

// Per-thread state, like thread locals in other languages.
#add_context thread_value: s64;

body :: (thread: *Thread) -> s64 {
    // Each thread gets its own context and temporary storage.
    assert(context.thread_index == thread.index);
    context.thread_value = 100;
    text := tprint("thread %", thread.index);
    assert(text.count != 0);

    // libc works in threads created by the forwarded `pthread_create`.
    buffer: [16] u8;
    snprintf(buffer.data, buffer.count, "%.3f", 2.5);
    assert(to_string(buffer.data) == "2.500");

    values := NewArray(64, int);
    array_free(values);

    atomic_add(*counter, 1);
    return 0;
}

#program_export "main"
main_c :: (argc: s32, argv: **u8) -> s32 #c_call {
    if sd.got.result.success == 0 {
      return 1;
    }
    if sd.shim_init() != .NONE {
      return 2;
    }
    push_context __jai_runtime_init(argc, argv).* {
        context.thread_value = 7;
        threads: [4] Thread;
        for * threads assert(thread_init(it, body));
        for * threads thread_start(it);
        for * threads {
            while !thread_is_done(it, -1) {}
            thread_deinit(it);
        }
        assert(counter == threads.count);
        assert(context.thread_value == 7);
    }
    return 0;
}
