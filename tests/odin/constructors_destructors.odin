package constructors_destructors

import "base:runtime"

import sd "../.."

foreign import lib "system:lib"
foreign lib {
    order: [4]i32
    order_count: i32
    constructor_argc: i32
}

record :: proc "contextless" (id: i32) {
    order[order_count] = id
    order_count += 1
}

@(init)
odin_init :: proc "contextless" () {
    record(2)
}

@(fini)
odin_fini :: proc "contextless" () {
    record(3)
}

@(export, link_name = "odin_main")
main :: proc "c" (argc: i32, argv: [^]cstring) -> i32 {
    // Nothing else runs them.
    runtime.assert_contextless(order_count == 0)
    runtime.assert_contextless(sd.got.result.success != 0)

    // Same order as for a normal dynamic Odin binary: C constructors, `@(init)`, `@(fini)`, C
    // destructors.
    sd.run_init(argc, argv)
    sd.init(argc, argv)
    context = runtime.default_context()
    assert(order_count == 2)
    assert(order[0] == 1)
    assert(order[1] == 2)
    assert(constructor_argc == argc)

    sd.deinit()
    sd.run_fini()
    assert(order_count == 4)
    assert(order[2] == 3)
    assert(order[3] == 4)
    return 0
}
