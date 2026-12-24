const std = @import("std");
const sd = @import("static_dynamic");

// Disable default `_start` zig want to generate since `static_dynamic.h` already defines it.
pub const _start = {};

// Imports from `lib.c`
extern fn lib_greet(name: [*:0]const u8) void;
extern fn lib_range(n: c_int) ?[*]c_int;
extern fn lib_sum(values: [*]const c_int, n: c_int) c_int;
extern fn lib_free(values: [*]c_int) void;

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

    _ = std.c.printf("libc printf\n");
    lib_greet("zig");
    const values = lib_range(5) orelse {
        return 3;
    };
    std.debug.print("std.debug.print sum: {d}\n", .{lib_sum(values, 5)});
    lib_free(values);

    return 0;
}
