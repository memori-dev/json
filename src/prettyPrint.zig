const std = @import("std");
const json = @import("./parse/parse.zig");

fn writeDepth(writer: *std.Io.Writer, depth: usize) !void {
	for (0..depth) |_| _ = try writer.write("   ");
}

fn printArrayList(comptime T: type, comptime childT: type, writer: *std.Io.Writer, val: T, depth: usize) !void {
	try writer.print("std.ArrayList({any}) {{\n", .{T});
	for (val.items) |v| {
		try writeDepth(writer, depth + 1);
		try printType(childT, writer, v, depth + 1);
		_ = try writer.write(",\n");
	}
	try writeDepth(writer, depth);
	_ = try writer.write("}}");
}

fn printHashmap(comptime T: type, _: *std.Io.Writer, val: T, _: usize) !void {
	var iter = val.iterator();
	while (iter.next()) |_| {
		// TODO print key & value
	}
}

fn printStruct(comptime T: type, writer: *std.Io.Writer, val: T, depth: usize) !void {
	try writer.print("{any} {{\n", .{T});

	inline for (@typeInfo(T).@"struct".fields) |field| {
		try writeDepth(writer, depth+1);
		try writer.print("{s}: ", .{field.name});
		try printType(field.type, writer, @field(val, field.name), depth+1);
		_ = try writer.write(",\n");
	}

	try writeDepth(writer, depth);
	_ = try writer.write("}");
}

fn printType(comptime T: type, writer: *std.Io.Writer, val: T, depth: usize) error{WriteFailed}!void {
	switch (@typeInfo(T)) {
		.type, .void, .bool, .int, .float, .comptime_float, .comptime_int => return writer.print("{any}", .{val}),

		.noreturn, .undefined, .null => unreachable,

		.pointer => |v| switch (v.size) {
			.one => {
				if (v.is_const) _ = try writer.write("const ");
				try writer.print("{*} (", .{val});
				try printType(v.child, writer, val.*, depth);
				_ = try writer.write(")");
				return;
			},
			.slice => {
				// TODO sentinel?
				_ = try writer.write("[]");
				if (v.is_const) _ = try writer.write("const ");
				try writer.print("{any}", .{v.child});

				if (v.child == u8) try writer.print(" (\"{s}\")", .{val})
				else {
					_ = try writer.write(" {\n");
					for (val) |elem| {
						try writeDepth(writer, depth + 1);
						try printType(v.child, writer, elem, depth + 1);
						_ = try writer.write(",\n");
					}
					try writeDepth(writer, depth);
					_ = try writer.write("}");
				}

				return;
			},
			// TODO .many & .c
			else => {
				std.debug.print("ptr {any} {any}\n", .{T, v});
				unreachable;
			},
		},

		.array => |v| {
			// TODO sentinel
			try writer.print("[{d}]{any} {{\n", .{v.len, v.child});
			for (val) |elem| {
				try writeDepth(writer, depth + 1);
				try printType(v.child, writer, elem, depth + 1);
				_ = try writer.write(",\n");
			}

			try writeDepth(writer, depth);
			_ = try writer.write("}");
			return;
		},

		.@"struct" => {
			// arrays
			if (@hasDecl(T, "Slice") and @typeInfo(T.Slice) == .pointer) {
				const pi = @typeInfo(T.Slice).pointer;
				if (T == json.Array(pi.child, null) or T == json.Array(pi.child, pi.alignment)) return printArrayList(T, pi.child, writer, val, depth);
			}

			// hashmap
			if (@hasDecl(T, "KV")) return printHashmap(T, writer, val, depth);

			// struct
			return printStruct(T, writer, val, depth);
		},

		.optional => |v| {
			if (val == null) _ = try writer.write("null")
			else try printType(v.child, writer, val.?, depth);
			return;
		},

		.error_union => unreachable,
		.error_set => unreachable,
		.@"enum" => return writer.print(".{s}", .{@tagName(val)}),

		.@"union" => switch (val) {
			inline else => |unwrap| {
				try writer.print(".{s} (", .{@tagName(val)});
				try printType(@TypeOf(unwrap), writer, unwrap, depth);
				_ = try writer.write(")");
				return;
			},
		},

		.@"fn" => return writer.print("{any}", .{T}),

		.@"opaque" => unreachable,
		.frame, .@"anyframe" => unreachable,
		.vector => unreachable,
		.enum_literal => unreachable,
	}

	unreachable;
}

pub fn prettyprint(writer: *std.Io.Writer, val: anytype) !void {
	return printType(@TypeOf(val), writer, val, 0);
}

pub fn testing() !void {
	var stdout_buffer: [1024]u8 = undefined;
	var stdout_writer = std.fs.File.stdout().writer(&stdout_buffer);
	const stdout = &stdout_writer.interface;

	const Testing = struct {
		const Self = @This();

		var iVal = [3]u8{7,8,9};

		a: i64 = 39,
		b: bool = false,
		c: f32 = 1.23,
		d: void = {},
		e: ?void = null,
		f: ?bool = true,
		g: type = std.ArrayList(u8),
		h: *const i8 = &11,
		i: []u8 = &Self.iVal,
		j: [8]u8 = [8]u8{1,2,3,4,5,6,7,8},
		k: enum{one, two, three} = .three,
		l: union(enum) {
			uno: i1,
			dos: bool,
			tres: u1,
		} = .{.uno = 0},
		m: fn(i16, []const u8) void = struct {fn testing(_: i16, _: []const u8) void {}}.testing,
		n: struct {
			x: bool = true,
			y: f128 = 9.99999999,
			z: [4]u8 = [4]u8{1,2,4,5},
		} = .{},
	};

	const a = Testing{};
	try prettyprint(Testing, stdout, a);
	_ = try stdout.writeByte('\n');
	try stdout.flush();
}
