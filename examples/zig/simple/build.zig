const std = @import("std");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    // The example cannot access `static_dynamic.zig` from the root, so create a module for it.
    const sd_mod = b.createModule(.{
        .root_source_file = b.path("../../../static_dynamic.zig"),
        .target = target,
        .optimize = optimize,
    });

    const mod = b.createModule(.{
        .root_source_file = b.path("app.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{.{ .name = "static_dynamic", .module = sd_mod }},
        // When trying to link with musl, zig seems to always link crt1.o as well which also defines
        // `_start` symbol and this causes the symbol collision
        .link_libc = false,
    });

    const sd_c = b.addWriteFiles().add("static_dynamic.c",
        \\#define SD_IMPLEMENTATION
        \\#include "static_dynamic.h"
    );
    mod.addCSourceFile(.{ .file = sd_c, .flags = &.{"-fno-stack-protector"} });
    mod.addIncludePath(b.path("../../../"));

    const exe = b.addExecutable(.{ .name = "app", .root_module = mod });
    b.installArtifact(exe);

    const run_cmd = b.addRunArtifact(exe);
    run_cmd.addPassthruArgs();
    b.step("run", "Run the app").dependOn(&run_cmd.step);
}
