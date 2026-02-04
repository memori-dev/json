const std = @import("std");
const json = @import("./parse/parse.zig");

// TODO remove depth, currently just used for debugPrint

fn debugPrint(depth: usize, comptime fmt: []const u8, data: anytype) void {
	for (0..depth) |_| std.debug.print("   ", .{});
	std.debug.print(fmt, data);
}

fn deinitArray(comptime T: type, comptime childT: type, alloc: std.mem.Allocator, val: *T, depth: usize) void {
	for (val.items) |*v| deinitType(childT, alloc, v, depth + 1);
}

fn deinitStringHashmap(comptime T: type, alloc: std.mem.Allocator, val: *T, depth: usize) void {
	const temp: T.KV = undefined;
	const childType = @TypeOf(temp.value);

	var iter = val.iterator();
	while (iter.next()) |v| {
		alloc.free(v.key_ptr.*);
		deinitType(childType, alloc, v.value_ptr, depth + 1);
	}
}

fn deinitStruct(comptime T: type, alloc: std.mem.Allocator, val: *T, depth: usize) void {
	inline for (@typeInfo(T).@"struct".fields) |field|
		deinitType(field.type, alloc, &@field(val, field.name), depth + 1);
}

fn deinitType(comptime T: type, alloc: std.mem.Allocator, val: *T, depth: usize) void {
	switch (@typeInfo(T)) {
		.bool, .int, .float => return,

		.optional => |v| {
			if (val.* == null) return;
			deinitType(v.child, alloc, &(val.*.?), depth + 1);
		},

		.@"struct" => {
			// arrays
			if (@hasDecl(T, "Slice") and @typeInfo(T.Slice) == .pointer) {
				const pi = @typeInfo(T.Slice).pointer;
				if (T == std.ArrayListAligned(pi.child, null) or T == std.ArrayListAligned(pi.child, pi.alignment)) {
					deinitArray(T, pi.child, alloc, val, depth + 1);
					val.deinit(alloc);
					return;
				}
			}

			// hashmap
			if (@hasDecl(T, "KV")) {
				deinitStringHashmap(T, alloc, val, depth + 1);
				val.deinit(alloc);
				return;
			}

			// struct
			deinitStruct(T, alloc, val, depth + 1);
		},

		// tagged union
		.@"union" => switch (val.*) {
			inline else => |*v| deinitType(@TypeOf(v.*), alloc, v, depth + 1),
		},

		else => unreachable,
	}
}

pub fn deinit(comptime T: type, alloc: std.mem.Allocator, val: *T) void {
	deinitType(T, alloc, val, 0);
}
