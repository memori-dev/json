const std = @import("std");
const parse = @import("json").parse;

const medium = @embedFile("./medium.json");

const CBAvatar = struct {
	url: []const u8,
};

const CBGravatar = struct {
	avatars: std.ArrayList(CBAvatar),
};

const CBGithub = struct {
	followers: usize,
};

const CBName = struct {
	fullName: []const u8,
};

const CBPerson = struct {
	name:     CBName,
	github:   CBGithub,
	gravatar: CBGravatar,
};

const MediumPayload = struct {
	person:  CBPerson,
	company: ?[]const u8,
};

fn mediumTest(alloc: std.mem.Allocator) void {
	var reader = std.Io.Reader.fixed(medium);
	_ = parse(MediumPayload, alloc, &reader) catch unreachable;
}

fn benchmarkDecodeMedium() void {
	var arenaState = std.heap.ArenaAllocator.init(std.heap.page_allocator);
	defer arenaState.deinit();
	const alloc = arenaState.allocator();

	const n = 1000;
	const start = std.time.Instant.now() catch unreachable;
	for (0..n) |_| mediumTest(alloc);
	const end = std.time.Instant.now() catch unreachable;

	std.debug.print("BenchmarkDecodeMedium\n\tavg time {d}\n\tavg alloc {d}\n", .{
		@divFloor(end.since(start), n), @divFloor(arenaState.state.end_index, n),
	});
}

pub fn main() void {
	benchmarkDecodeMedium();
}
