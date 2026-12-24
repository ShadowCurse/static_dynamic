package exit

import "base:runtime"
import "core:c/libc"

import sd "../.."

@(export, link_name = "odin_main")
main :: proc "c" (argc: i32, argv: [^]cstring) -> i32 {
    runtime.assert_contextless(sd.got.result.success != 0)
    runtime.assert_contextless(sd.shim_init() == .None)
    sd.init(argc, argv)
    defer sd.deinit()

    libc.printf("output must be flushed\n")
    return 3
}
