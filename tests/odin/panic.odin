package panic

import "base:runtime"

import sd "../.."

@(export, link_name = "odin_main")
main :: proc "c" (argc: i32, argv: [^]cstring) -> i32 {
    runtime.assert_contextless(sd.got.result.success != 0)
    runtime.assert_contextless(sd.shim_init() == .None)
    sd.init(argc, argv)
    context = runtime.default_context()

    panic("panic on purpose, the message has to name this file")
}
