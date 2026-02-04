const std = @import("std");

pub fn build(b: *std.Build) void {
	const target = b.standardTargetOptions(.{});
	const optimize = b.standardOptimizeOption(.{});

	// module
	const libMod = b.addModule("json", .{
		.root_source_file = b.path("src/root.zig"),
		.target = target,
		.optimize = optimize,
	});
	const tests = b.addTest(.{.root_module = libMod});
	const tests_run = b.addRunArtifact(tests);
	const tests_step = b.step("test", "Run tests");
	tests_step.dependOn(&tests_run.step);
	b.getInstallStep().dependOn(tests_step);

	// bench
	const benchMod = b.createModule(.{
		.root_source_file = b.path("bench/bench.zig"),
		.target = target, .optimize = .Debug,
	});
	benchMod.addImport("json", libMod);
	const benchExe = b.addExecutable(.{
		.name = "bench",
		.root_module = benchMod,
	});
	b.installArtifact(benchExe);
}
