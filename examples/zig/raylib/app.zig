const std = @import("std");
const sd = @import("static_dynamic");

// Disable default `_start` zig want to generate since `static_dynamic.h` already defines it.
pub const _start = {};

// Imports from `libraylib.so`
const Color = extern struct {
    r: u8 = 0,
    g: u8 = 0,
    b: u8 = 0,
    a: u8 = 0,
};
const RED: Color = .{ .r = 230, .g = 41, .b = 55, .a = 255 };
const BLACK: Color = .{ .a = 255 };

const Vector2 = extern struct {
    x: f32 = 0.0,
    y: f32 = 0.0,
};

extern fn InitWindow(width: c_int, height: c_int, title: [*:0]const u8) void;
extern fn SetTargetFPS(fps: c_int) void;
extern fn WindowShouldClose() bool;
extern fn GetFrameTime() f32;
extern fn BeginDrawing() void;
extern fn ClearBackground(color: Color) void;
extern fn DrawCircleV(center: Vector2, radius: f32, color: Color) void;
extern fn DrawText(text: [*:0]const u8, x: c_int, y: c_int, size: c_int, color: Color) void;
extern fn EndDrawing() void;
extern fn CloseWindow() void;

// Imports from `libm.so.6`
extern fn sinf(x: f32) f32;

export fn main(argc: u64, argv: [*]const [*:0]const u8) callconv(.c) i32 {
    sd.init(argc, argv);

    if (sd.got.result.success == 0) {
        // No libc to call, so only raw syscalls work here.
        const message = "error during linker loading, aborting\n";
        _ = std.os.linux.write(std.os.linux.STDERR_FILENO, message, message.len);
        return 1;
    }
    if (sd.shim_init() != .none) {
        for (0..sd.shim_targets_count.*) |i| {
            const name = sd.shim_targets_names[i] orelse continue;
            if (sd.shim_targets[i] == null) {
                std.debug.print("missing {s} symbol\n", .{name});
            }
        }
        return 2;
    }
    sd.run_init(@intCast(argc), argv);
    defer sd.run_fini();

    _ = std.c.printf("dynamic libc argc %lu\n", argc);
    for (0..argc) |i| {
        _ = std.c.printf("argv[%lu] %s\n", i, argv[i]);
    }

    InitWindow(1280, 720, "test");
    SetTargetFPS(60);

    var t: f32 = 0.0;
    var d: f32 = 1.0;
    const left_border = 10.0;
    const right_border = 1260.0;
    var p: Vector2 = .{ .x = left_border, .y = 200.0 };

    while (!WindowShouldClose()) {
        const dt = GetFrameTime();

        t += dt;
        p.x += d * 200.0 * dt;
        if (right_border < p.x) {
            d *= -1.0;
            p.x = right_border;
        }
        if (p.x < left_border) {
            d *= -1.0;
            p.x = left_border;
        }
        p.y = sinf(20.0 * t) + 700.0;

        BeginDrawing();
        ClearBackground(BLACK);
        DrawCircleV(p, 10.0, RED);
        DrawText("static_dynamic demo", 120, 250, 100, RED);
        EndDrawing();
    }
    CloseWindow();
    _ = std.c.printf("End of the demo\n");
    return 0;
}
