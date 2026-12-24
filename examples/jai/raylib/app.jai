#import "Basic";
sd :: #import,file "../../../static_dynamic.jai";

Color :: struct {
    r, g, b, a: u8;
}
RED   :: Color.{230, 41, 55, 255};
BLACK :: Color.{0, 0, 0, 255};

Vector2 :: struct {
    x, y: float32;
}

sinf                :: (x: float32) -> float32 #foreign "sinf";
init_window         :: (width: s32, height: s32, title: *u8) #foreign "InitWindow";
set_target_fps      :: (fps: s32) #foreign "SetTargetFPS";
window_should_close :: () -> bool #foreign "WindowShouldClose";
get_frame_time      :: () -> float32 #foreign "GetFrameTime";
begin_drawing       :: () #foreign "BeginDrawing";
clear_background    :: (color: Color) #foreign "ClearBackground";
draw_circle_v       :: (center: Vector2, radius: float32, color: Color) #foreign "DrawCircleV";
draw_text           :: (text: *u8, x: s32, y: s32, size: s32, color: Color) #foreign "DrawText";
end_drawing         :: () #foreign "EndDrawing";
close_window        :: () #foreign "CloseWindow";

#program_export "main"
main_c :: (argc: s32, argv: **u8) -> s32 #c_call {
    if sd.got.result.success == 0 {
      return 1;
    }
    shim_error := sd.shim_init();
    push_context sd.init(argc, argv).* {
        if shim_error != .NONE {
            names := sd.shim_targets_names();
            for target, i: sd.shim_targets() {
                if names[i] && !target {
                    print("missing % symbol, is libraylib.so in LD_LIBRARY_PATH?\n", to_string(names[i]));
                }
            }
            return 2;
        }
        sd.run_init(argc, argv);
        defer sd.run_fini();

        print("dynamic libc argc %\n", argc);
        for get_command_line_arguments() print("argv[%] %\n", it_index, it);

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
        print("End of the demo\n");
    }
    return 0;
}
