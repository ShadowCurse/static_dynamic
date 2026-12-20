const sd = @import("static_dynamic");
const utils = @import("util.zig");

pub const _start = {};

export fn main(argc: u64, argv: [*]const [*:0]const u8) callconv(.c) i32 {
    sd.init(argc, argv);

    utils.assert(sd.got.result.success != 0);
    utils.assert(@as(u64, @intFromPtr(sd.got.fns.dlopen)) != 0);
    utils.assert(@as(u64, @intFromPtr(sd.got.fns.dlsym)) != 0);
    utils.assert(@as(u64, @intFromPtr(sd.got.fns.dlclose)) != 0);
    utils.assert(@as(u64, @intFromPtr(sd.got.fns.dlerror)) != 0);

    const libc = sd.got.fns.dlopen("libc.so.6", .{ .NOW = true });

    const puts: ?*const fn ([*:0]const u8) callconv(.c) i32 = @ptrCast(sd.got.fns.dlsym(libc, "puts"));
    utils.assert(puts != null);

    _ = puts.?("output must be flushed");
    return 3;
}
