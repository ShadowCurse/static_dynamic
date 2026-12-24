package fallback

import "base:runtime"

import sd "../.."

@(thread_local)
tl: u32
@(thread_local)
tl_array: [8]u64

@(init)
set_tl :: proc "contextless" () {
    tl = 5
}

@(export, link_name = "odin_main")
main :: proc "c" (argc: i32, argv: [^]cstring) -> i32 {
    // Sets up thread locals since the dynamic linker did not.
    error := sd.c_tls_init((^u64)(uintptr(argv) - size_of(u64)))
    runtime.assert_contextless(error == .None)
    sd.init(argc, argv)
    defer sd.deinit()
    context = runtime.default_context()

    assert(sd.got.result.success == 0)
    assert(sd.got.result.error == .No_Bounce_Binary)

    assert(tl == 5)
    for value in tl_array {
        assert(value == 0)
    }
    tl += 65
    tl_array[3] = 0xbeef
    assert(tl == 70)
    assert(tl_array[3] == 0xbeef)

    return 0
}
