package threads

import "base:runtime"
import "core:c/libc"
import "core:sync"
import "core:thread"

import sd "../.."

@(thread_local)
tl: u32

counter: int

body :: proc() {
    // Each thread gets its own, zeroed, thread locals from the dynamic linker.
    assert(tl == 0)
    tl = 100

    // libc works in threads created by the forwarded `pthread_create`.
    buffer: [16]u8
    libc.snprintf(raw_data(buffer[:]), len(buffer), "%.3f", 2.5)
    assert(string(cstring(raw_data(buffer[:]))) == "2.500")

    values := make([]int, 64)
    delete(values)

    sync.atomic_add(&counter, 1)
}

@(export, link_name = "odin_main")
main :: proc "c" (argc: i32, argv: [^]cstring) -> i32 {
    runtime.assert_contextless(sd.got.result.success != 0)
    runtime.assert_contextless(sd.shim_init() == .None)

    sd.init(argc, argv)
    defer sd.deinit()
    context = runtime.default_context()

    tl = 7
    threads: [4]^thread.Thread
    for &t in threads {
        t = thread.create_and_start(body)
    }
    for t in threads {
        thread.join(t)
        thread.destroy(t)
    }
    assert(sync.atomic_load(&counter) == len(threads))
    // The threads wrote into their own copies.
    assert(tl == 7)
    return 0
}
