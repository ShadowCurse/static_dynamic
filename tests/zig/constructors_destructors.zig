const sd = @import("static_dynamic");
const utils = @import("util.zig");

pub const _start = {};

pub const order = @extern(*const [4]i32, .{ .name = "order" });
pub const order_count = @extern(*const i32, .{ .name = "order_count" });
pub const constructor_argc = @extern(*const i32, .{ .name = "constructor_argc" });

export fn main(argc: u64, argv: [*]const [*:0]const u8) callconv(.c) i32 {
    sd.init(argc, argv);
    utils.assert(sd.got.result.success != 0);
    // Nothing else runs them.
    utils.assert_eq(order_count.*, 0);

    sd.run_init(@intCast(argc), argv);
    utils.assert_eq(order_count.*, 1);
    utils.assert_eq(order[0], 1);
    utils.assert_eq(constructor_argc.*, @intCast(argc));

    sd.run_fini();
    utils.assert_eq(order_count.*, 2);
    utils.assert_eq(order[1], 2);
    return 0;
}
