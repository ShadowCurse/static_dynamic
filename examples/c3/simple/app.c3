module app;
import sd;

struct Color
{
    char r, g, b, a;
}
const Color RED = { 230, 41, 55, 255 };
const Color BLACK = { 0, 0, 0, 255 };

struct Vector2
{
    float x, y;
}

alias PrintfFn = fn CInt(ZString format, ...);
alias SinfFn = fn float(float x);
alias InitWindowFn = fn void(CInt width, CInt height, ZString title);
alias SetTargetFpsFn = fn void(CInt fps);
alias WindowShouldCloseFn = fn bool();
alias GetFrameTimeFn = fn float();
alias VoidFn = fn void();
alias ClearBackgroundFn = fn void(Color color);
alias DrawCircleVFn = fn void(Vector2 center, float radius, Color color);
alias DrawTextFn = fn void(ZString text, CInt x, CInt y, CInt size, Color color);

fn CInt main_c(CInt argc, ZString* argv) @export("main")
{
    if (sd::got.result.success == 0)
    {
        Error error = sd::c_tls_init((ulong*)argv - 1);
        assert(error == Error.NONE);

        // No libc to call, so only raw syscalls work here.
        String message = "error during linker loading, aborting\n";
        @syscall(env::X86_64 ??? 1 : 64, 2, (uptr)message.ptr, message.len);
        return 1;
    }
    if (sd::shim_init() != ShimError.NONE) return 2;

    void* libc = sd::got.fns.dlopen("libc.so.6", sd::RTLD_NOW);
    void* libm = sd::got.fns.dlopen("libm.so.6", sd::RTLD_NOW);
    void* raylib = sd::got.fns.dlopen("libraylib.so", sd::RTLD_NOW);

    PrintfFn printf = (PrintfFn)sd::got.fns.dlsym(libc, "printf");

    printf("dynamic libc argc %d\n", argc);
    for (CInt i = 0; i < argc; i++) printf("argv[%d] %s\n", i, argv[i]);

    printf("libc.so is %p\n", libc);
    printf("libm.so is %p\n", libm);
    printf("raylib.so is %p\n", raylib);

    sd::got.fns.dlopen("libfoo.so", sd::RTLD_NOW);
    printf("libfoo: %s\n", sd::got.fns.dlerror());

    if (libm != null && raylib != null)
    {
        printf("Demo time\n");

        SinfFn sinf = (SinfFn)sd::got.fns.dlsym(libm, "sinf");
        InitWindowFn init_window = (InitWindowFn)sd::got.fns.dlsym(raylib, "InitWindow");
        SetTargetFpsFn set_target_fps = (SetTargetFpsFn)sd::got.fns.dlsym(raylib, "SetTargetFPS");
        WindowShouldCloseFn window_should_close =
            (WindowShouldCloseFn)sd::got.fns.dlsym(raylib, "WindowShouldClose");
        GetFrameTimeFn get_frame_time = (GetFrameTimeFn)sd::got.fns.dlsym(raylib, "GetFrameTime");
        VoidFn begin_drawing = (VoidFn)sd::got.fns.dlsym(raylib, "BeginDrawing");
        ClearBackgroundFn clear_background = (ClearBackgroundFn)sd::got.fns.dlsym(raylib, "ClearBackground");
        DrawCircleVFn draw_circle_v = (DrawCircleVFn)sd::got.fns.dlsym(raylib, "DrawCircleV");
        DrawTextFn draw_text = (DrawTextFn)sd::got.fns.dlsym(raylib, "DrawText");
        VoidFn end_drawing = (VoidFn)sd::got.fns.dlsym(raylib, "EndDrawing");
        VoidFn close_window = (VoidFn)sd::got.fns.dlsym(raylib, "CloseWindow");

        init_window(1280, 720, "test");
        set_target_fps(60);

        float t = 0.0;
        float d = 1.0;
        float left_border = 10.0;
        float right_border = 1260.0;
        Vector2 p = { left_border, 200.0 };

        while (!window_should_close())
        {
            float dt = get_frame_time();

            t += dt;
            p.x += d * 200.0 * dt;
            if (right_border < p.x)
            {
                d *= -1.0;
                p.x = right_border;
            }
            if (p.x < left_border)
            {
                d *= -1.0;
                p.x = left_border;
            }
            p.y = sinf(20.0 * t) + 700.0;

            begin_drawing();
            clear_background(BLACK);
            draw_circle_v(p, 10.0, RED);
            draw_text("static_dynamic demo", 120, 250, 100, RED);
            end_drawing();
        }
        close_window();
        printf("End of the demo\n");
        sd::got.fns.dlclose(raylib);
    } else {
        printf("Cannot load raylib, so no demo\n");
    }
    return 0;
}
