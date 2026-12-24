module app;
import sd, std::io, std::math;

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

extern fn void init_window(CInt width, CInt height, ZString title) @cname("InitWindow");
extern fn void set_target_fps(CInt fps) @cname("SetTargetFPS");
extern fn bool window_should_close() @cname("WindowShouldClose");
extern fn float get_frame_time() @cname("GetFrameTime");
extern fn void begin_drawing() @cname("BeginDrawing");
extern fn void clear_background(Color color) @cname("ClearBackground");
extern fn void draw_circle_v(Vector2 center, float radius, Color color) @cname("DrawCircleV");
extern fn void draw_text(ZString text, CInt x, CInt y, CInt size, Color color) @cname("DrawText");
extern fn void end_drawing() @cname("EndDrawing");
extern fn void close_window() @cname("CloseWindow");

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
    if (sd::shim_init() != ShimError.NONE)
    {
        ZString[] names = sd::shim_targets_names();
        foreach (i, target : sd::shim_targets())
        {
            if (names[i] != null && target == null) {
              io::eprintfn("missing %s symbol", names[i]);
            }
        }
        return 2;
    }
    sd::run_init(argc, argv);
    defer sd::run_fini();

    io::printfn("dynamic libc argc %d", argc);
    for (CInt i = 0; i < argc; i++) io::printfn("argv[%d] %s", i, argv[i]);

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
        p.y = math::sin(20.0f * t) + 700.0f;

        begin_drawing();
        clear_background(BLACK);
        draw_circle_v(p, 10.0, RED);
        draw_text("static_dynamic demo", 120, 250, 100, RED);
        end_drawing();
    }
    close_window();
    io::printn("End of the demo");
    return 0;
}
