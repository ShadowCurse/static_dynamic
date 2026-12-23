const std = @import("std");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    // The library is built like any other library, against the libc headers.
    const lib_mod = b.createModule(.{
        .target = target,
        .optimize = optimize,
        .link_libc = true,
        // Need to disable sanitize since in debug builds it is enabled by default, but
        // we don't provide the runtime for it
        .sanitize_c = .off,
    });
    lib_mod.addCSourceFile(.{ .file = b.path("lib.c"), .flags = &.{} });
    const lib = b.addObject(.{ .name = "lib", .root_module = lib_mod });

    // The example cannot access `static_dynamic.zig` from the root, so create a module for it.
    const static_dynamic_zig = b.createModule(.{
        .root_source_file = b.path("../../../static_dynamic.zig"),
        .target = target,
        .optimize = optimize,
    });

    const app_mod = b.createModule(.{
        .root_source_file = b.path("app.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{.{ .name = "static_dynamic", .module = static_dynamic_zig }},
        .link_libc = true,
        .sanitize_c = .off,
    });
    const app = b.addObject(.{ .name = "app", .root_module = app_mod });

    const static_dynamic_c_mod = b.createModule(.{
        .root_source_file = null,
        .target = target,
        .optimize = optimize,
        .link_libc = false,
        .sanitize_c = .off,
    });
    const static_dynamic_c = b.addWriteFiles().add("static_dynamic.c",
        \\#define SD_IMPLEMENTATION
        \\#include "static_dynamic.h"
    );
    static_dynamic_c_mod.addCSourceFile(.{ .file = static_dynamic_c, .flags = &.{"-fno-stack-protector"} });
    static_dynamic_c_mod.addIncludePath(b.path("../../../"));
    const static_dynamic = b.addObject(.{ .name = "static_dynamic", .root_module = static_dynamic_c_mod });

    // Generate the shim for libc calls from the library.
    const gen_shim = b.addSystemCommand(&.{"python3"});
    gen_shim.addFileArg(b.path("../../../gen_shim.py"));
    gen_shim.addArg("-o");
    const shim_c = gen_shim.addOutputFileArg("static_dynamic_shim.c");
    gen_shim.addFileArg(lib.getEmittedBin());
    gen_shim.addFileArg(app.getEmittedBin());
    gen_shim.addArg("-d");
    gen_shim.addFileArg(static_dynamic.getEmittedBin());

    // This is just a link step
    const mod = b.createModule(.{
        .root_source_file = null,
        .target = target,
        .optimize = optimize,
        .link_libc = false,
        .sanitize_c = .off,
    });
    mod.addCSourceFile(.{ .file = shim_c, .flags = &.{"-fno-stack-protector"} });
    mod.addIncludePath(b.path("../../../"));
    mod.addObjectFile(lib.getEmittedBin());
    mod.addObjectFile(app.getEmittedBin());
    mod.addObjectFile(static_dynamic.getEmittedBin());

    const exe = b.addExecutable(.{ .name = "app", .root_module = mod });
    b.installArtifact(exe);

    const run_cmd = b.addRunArtifact(exe);
    run_cmd.addPassthruArgs();
    b.step("run", "Run the app").dependOn(&run_cmd.step);
}
