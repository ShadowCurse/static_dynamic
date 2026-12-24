package app

import "core:sys/linux"
import "base:runtime"

import sd "../../.."

Color :: struct {
    r, g, b, a: u8,
}
RED :: Color{230, 41, 55, 255}
BLACK :: Color{0, 0, 0, 255}

Vector2 :: [2]f32

printf_fn :: #type proc "c" (format: cstring, #c_vararg args: ..any) -> i32

@(export, link_name = "odin_main")
main :: proc "c" (argc: i32, argv: [^]cstring) -> i32 {
    if sd.got.result.success == 0 {
        error := sd.c_tls_init((^u64)(uintptr(argv) - size_of(u64)))
        runtime.assert_contextless(error == .None)

        // No libc to call, so only raw syscalls work here.
        linux.write(linux.STDERR_FILENO, transmute([]u8)string("error during linker loading, aborting\n"))
        return 1
    }

    sd.init(argc, argv)
    defer sd.deinit()

    libc := sd.got.fns.dlopen("libc.so.6", sd.RTLD_NOW)
    libm := sd.got.fns.dlopen("libm.so.6", sd.RTLD_NOW)
    raylib := sd.got.fns.dlopen("libraylib.so", sd.RTLD_NOW)

    printf := cast(printf_fn)sd.got.fns.dlsym(libc, "printf")

    printf("dynamic libc argc %d\n", argc)
    for i in 0 ..< argc {
        printf("argv[%d] %s\n", i, argv[i])
    }

    printf("libc.so is %p\n", libc)
    printf("libm.so is %p\n", libm)
    printf("raylib.so is %p\n", raylib)

    _ = sd.got.fns.dlopen("libfoo.so", sd.RTLD_NOW)
    printf("libfoo: %s\n", sd.got.fns.dlerror())

    if libm != nil && raylib != nil {
        printf("Demo time\n")

        sinf := cast(proc "c" (x: f32) -> f32)sd.got.fns.dlsym(libm, "sinf")
        InitWindow := cast(proc "c" (width, height: i32, title: cstring))sd.got.fns.dlsym(
            raylib,
            "InitWindow",
        )
        SetTargetFPS := cast(proc "c" (fps: i32))sd.got.fns.dlsym(raylib, "SetTargetFPS")
        WindowShouldClose := cast(proc "c" () -> bool)sd.got.fns.dlsym(raylib, "WindowShouldClose")
        GetFrameTime := cast(proc "c" () -> f32)sd.got.fns.dlsym(raylib, "GetFrameTime")
        BeginDrawing := cast(proc "c" ())sd.got.fns.dlsym(raylib, "BeginDrawing")
        ClearBackground := cast(proc "c" (color: Color))sd.got.fns.dlsym(raylib, "ClearBackground")
        DrawCircleV := cast(proc "c" (center: Vector2, radius: f32, color: Color))sd.got.fns.dlsym(
            raylib,
            "DrawCircleV",
        )
        DrawText := cast(proc "c" (text: cstring, x, y, size: i32, color: Color))sd.got.fns.dlsym(
            raylib,
            "DrawText",
        )
        EndDrawing := cast(proc "c" ())sd.got.fns.dlsym(raylib, "EndDrawing")
        CloseWindow := cast(proc "c" ())sd.got.fns.dlsym(raylib, "CloseWindow")

        InitWindow(1280, 720, "test")
        SetTargetFPS(60)

        t: f32 = 0.0
        d: f32 = 1.0
        left_border: f32 = 10.0
        right_border: f32 = 1260.0
        p := Vector2{left_border, 200.0}

        for !WindowShouldClose() {
            dt := GetFrameTime()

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
            p.y = sinf(20.0 * t) + 700.0

            BeginDrawing()
            ClearBackground(BLACK)
            DrawCircleV(p, 10.0, RED)
            DrawText("static_dynamic demo", 120, 250, 100, RED)
            EndDrawing()
        }
        CloseWindow()
        printf("End of the demo\n")
        sd.got.fns.dlclose(raylib)
    } else {
        printf("Cannot load raylib, so no demo\n")
    }
    return 0
}
