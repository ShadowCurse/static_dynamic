package std

import "base:runtime"
import "core:fmt"
import "core:os"
import "core:strings"

import sd "../.."

@(thread_local)
tl: u32

@(init)
set_tl :: proc "contextless" () {
    tl = 5
}

@(export, link_name = "odin_main")
main :: proc "c" (argc: i32, argv: [^]cstring) -> i32 {
    runtime.assert_contextless(sd.got.result.success != 0)
    runtime.assert_contextless(sd.shim_init() == .None)

    sd.run_init(argc, argv)
    defer sd.run_fini()

    sd.init(argc, argv)
    defer sd.deinit()
    context = runtime.default_context()

    assert(tl == 5)
    tl += 1
    assert(tl == 6)

    assert(len(os.args) == int(argc))
    assert(os.args[0] == string(argv[0]))

    // The default allocator is backed by the forwarded `malloc`/`calloc`/`free`.
    values := make([dynamic]int)
    defer delete(values)
    for i in 0 ..< 1000 {
        append(&values, i)
    }
    assert(values[999] == 999)

    // The temporary allocator lives in a thread local.
    text := fmt.tprintf("%d %s", 42, "temp")
    assert(text == "42 temp")
    free_all(context.temp_allocator)

    builder := strings.builder_make()
    defer strings.builder_destroy(&builder)
    strings.write_string(&builder, "hello")
    strings.write_string(&builder, " world")
    assert(strings.to_string(builder) == "hello world")

    _, error := os.open("blah")
    assert(error != nil)

    fmt.println("fmt works")
    return 0
}
