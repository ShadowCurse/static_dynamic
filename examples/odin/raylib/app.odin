package app

import "base:runtime"
import "core:c/libc"
import "core:math"
import "core:sys/linux"
import rl "vendor:raylib"

import sd "../../.."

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

    libc.printf("dynamic libc argc %d\n", argc)
    for i in 0 ..< argc {
        libc.printf("argv[%d] %s\n", i, argv[i])
    }

    rl.InitWindow(1280, 720, "test")
    rl.SetTargetFPS(60)

    t: f32 = 0.0
    d: f32 = 1.0
    left_border: f32 = 10.0
    right_border: f32 = 1260.0
    p := rl.Vector2{left_border, 200.0}

    for !rl.WindowShouldClose() {
        dt := rl.GetFrameTime()

        t += dt
        p.x += d * 200.0 * dt
        if right_border < p.x {
            d *= -1.0
            p.x = right_border
        }
        if p.x < left_border {
            d *= -1.0
            p.x = left_border
        }
        p.y = math.sin(20.0 * t) + 700.0

        rl.BeginDrawing()
        rl.ClearBackground(rl.BLACK)
        rl.DrawCircleV(p, 10.0, rl.RED)
        rl.DrawText("static_dynamic demo", 120, 250, 100, rl.RED)
        rl.EndDrawing()
    }
    rl.CloseWindow()
    libc.printf("End of the demo\n")
    return 0
}
