sd :: #import,file "../../../static_dynamic.jai";

Color :: struct {
    r, g, b, a: u8;
}
RED   :: Color.{230, 41, 55, 255};
BLACK :: Color.{0, 0, 0, 255};

Vector2 :: struct {
    x, y: float32;
}

Printf_Fn      :: #type (format: *u8, args: ..Any) -> s32 #c_call;
Init_Window_Fn :: #type (width: s32, height: s32, title: *u8) #c_call;
Draw_Circle_Fn :: #type (center: Vector2, radius: float32, color: Color) #c_call;
Draw_Text_Fn   :: #type (text: *u8, x: s32, y: s32, size: s32, color: Color) #c_call;

raw_write :: (fd: u64, text: string) #no_context {
    number: u64 = 1; // SYS_write
    data := cast(u64) text.data;
    count := cast(u64) text.count;
    #asm SYSCALL_SYSRET {
        number === a;
        fd     === di;
        data   === si;
        count  === d;
        syscall rcx: gpr === c, r11: gpr === 11, number, fd, data, count;
    }
}

#program_export "main"
main_c :: (argc: s32, argv: **u8) -> s32 #c_call {
    if sd.got.result.success == 0 {
        // No libc to call, so only raw syscalls work here.
        raw_write(2, "error during linker loading, aborting\n");
        return 1;
    }
    if sd.shim_init() != .NONE {
        return 2;
    }

    libc   := sd.got.fns.dlopen("libc.so.6", sd.RTLD_NOW);
    libm   := sd.got.fns.dlopen("libm.so.6", sd.RTLD_NOW);
    raylib := sd.got.fns.dlopen("libraylib.so", sd.RTLD_NOW);

    printf := cast(Printf_Fn) sd.got.fns.dlsym(libc, "printf");

    printf("dynamic libc argc %d\n", argc);
    for i: 0..argc - 1 printf("argv[%d] %s\n", i, argv[i]);

    printf("libc.so is %p\n", libc);
    printf("libm.so is %p\n", libm);
    printf("raylib.so is %p\n", raylib);

    sd.got.fns.dlopen("libfoo.so", sd.RTLD_NOW);
    printf("libfoo: %s\n", sd.got.fns.dlerror());

    if libm && raylib {
        printf("Demo time\n");

        sinf                := cast(#type (x: float32) -> float32 #c_call) sd.got.fns.dlsym(libm, "sinf");
        init_window         := cast(Init_Window_Fn) sd.got.fns.dlsym(raylib, "InitWindow");
        set_target_fps      := cast(#type (fps: s32) #c_call) sd.got.fns.dlsym(raylib, "SetTargetFPS");
        window_should_close := cast(#type () -> bool #c_call) sd.got.fns.dlsym(raylib, "WindowShouldClose");
        get_frame_time      := cast(#type () -> float32 #c_call) sd.got.fns.dlsym(raylib, "GetFrameTime");
        begin_drawing       := cast(#type () #c_call) sd.got.fns.dlsym(raylib, "BeginDrawing");
        clear_background    := cast(#type (color: Color) #c_call) sd.got.fns.dlsym(raylib, "ClearBackground");
        draw_circle_v       := cast(Draw_Circle_Fn) sd.got.fns.dlsym(raylib, "DrawCircleV");
        draw_text           := cast(Draw_Text_Fn) sd.got.fns.dlsym(raylib, "DrawText");
        end_drawing         := cast(#type () #c_call) sd.got.fns.dlsym(raylib, "EndDrawing");
        close_window        := cast(#type () #c_call) sd.got.fns.dlsym(raylib, "CloseWindow");

        init_window(1280, 720, "test");
        set_target_fps(60);

        t: float32 = 0;
        d: float32 = 1;
        left_border: float32 = 10;
        right_border: float32 = 1260;
        p := Vector2.{left_border, 200};

        while !window_should_close() {
            dt := get_frame_time();

            t += dt;
            p.x += d * 200 * dt;
            if right_border < p.x {
                d *= -1;
                p.x = right_border;
            }
            if p.x < left_border {
                d *= -1;
                p.x = left_border;
            }
            p.y = sinf(20 * t) + 700;

            begin_drawing();
            clear_background(BLACK);
            draw_circle_v(p, 10, RED);
            draw_text("static_dynamic demo", 120, 250, 100, RED);
            end_drawing();
        }
        close_window();
        printf("End of the demo\n");
        sd.got.fns.dlclose(raylib);
    } else {
        printf("Cannot load raylib, so no demo\n");
    }

    return 0;
}
