const std = @import("std");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    // tests cannot access `static_dynamic.zig` from the root, so create a module for them
    const sd_mod = b.createModule(.{
        .root_source_file = b.path("../../static_dynamic.zig"),
        .target = target,
        .optimize = optimize,
    });

    const exe = create_exe(b, target, optimize, sd_mod, "static_dynamic", "static_dynamic_test.zig");
    b.installArtifact(exe);

    const run_step = b.step("run", "Run the app");
    const run_cmd = b.addRunArtifact(exe);
    run_step.dependOn(&run_cmd.step);

    run_cmd.step.dependOn(b.getInstallStep());
    run_cmd.addPassthruArgs();
}

fn create_exe(
    b: *std.Build,
    target: std.Build.ResolvedTarget,
    optimize: std.builtin.OptimizeMode,
    sd_mod: *std.Build.Module,
    name: []const u8,
    root: []const u8,
) *std.Build.Step.Compile {
    const mod = b.createModule(.{
        .root_source_file = b.path(root),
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
    var flags: std.ArrayList([]const u8) = .empty;
    flags.append(b.allocator, "-fno-stack-protector") catch @panic("OOM");
    mod.addCSourceFile(.{ .file = sd_c, .flags = flags.items });
    mod.addIncludePath(b.path("../../"));

    return b.addExecutable(.{ .name = name, .root_module = mod });
}
