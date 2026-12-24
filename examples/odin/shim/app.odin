package app

import "base:runtime"
import "core:c/libc"
import "core:fmt"
import "core:sys/linux"

import sd "../../.."

foreign import lib "system:lib"

@(default_calling_convention = "c")
foreign lib {
    lib_greet :: proc(name: cstring) ---
    lib_range :: proc(n: i32) -> [^]i32 ---
    lib_sum :: proc(values: [^]i32, n: i32) -> i32 ---
    lib_free :: proc(values: [^]i32) ---
}

@(thread_local)
tl_counter: u32

@(export, link_name = "odin_main")
main :: proc "c" (argc: i32, argv: [^]cstring) -> i32 {
    if sd.got.result.success == 0 {
        error := sd.c_tls_init((^u64)(uintptr(argv) - size_of(u64)))
        runtime.assert_contextless(error == .None)

        // No libc to call, so only raw syscalls work here.
        linux.write(linux.STDERR_FILENO, transmute([]u8)string("error during linker loading, aborting\n"))
        return 1
    }
    if sd.shim_init() != .None {
        // Missing imports have nil slots.
        names := sd.shim_targets_names()
        for slot, i in sd.shim_targets() {
            if names[i] != nil && slot == nil {
                linux.write(linux.STDERR_FILENO, transmute([]u8)string("missing "))
                linux.write(linux.STDERR_FILENO, transmute([]u8)string(names[i]))
                linux.write(linux.STDERR_FILENO, transmute([]u8)string(" symbol\n"))
            }
        }
        return 2
    }
    sd.run_init(argc, argv)
    defer sd.run_fini()

    sd.init(argc, argv)
    defer sd.deinit()
    context = runtime.default_context()

    libc.printf("libc printf\n")
    lib_greet("odin")
    values := lib_range(5)
    if values == nil {
        return 3
    }
    sum := lib_sum(values, 5)
    lib_free(values)
    // libc `printf` is buffered, while `fmt` writes straight to the fd.
    libc.fflush(nil)

    fmt.printfln("fmt sum: %d", sum)

    // The default allocator is backed by the forwarded `malloc`/`calloc`/`free`.
    squares := make([dynamic]int)
    defer delete(squares)
    for i in 1 ..= 5 {
        append(&squares, i * i)
    }
    fmt.println("odin allocator:", squares[:])

    tl_counter += 1
    fmt.println("thread local:", tl_counter)

    return 0
}
