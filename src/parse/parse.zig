const std = @import("std");
const assert = std.debug.assert;

const array       = @import("./array.zig");
const boolean     = @import("./bool.zig");
const discard     = @import("./discard.zig");
const number      = @import("./number.zig");
const object      = @import("./object.zig");
const optional    = @import("./optional.zig");
const pointer     = @import("./pointer.zig");
const string      = @import("./string.zig");
const taggedUnion = @import("./taggedUnion.zig");

// having multiple StringArrayHashMapUnmanaged with the same value type will result in the first receiving every value
//// TODO disallow or create a wrapper w a fn for matching against names?

pub const Type = enum {
	const Self = @This();

	string,
	number,
	bool,
	optional,
	object,
	array,

	pub fn isValidFor(self: Self, comptime T: type) bool {
		const ti = @typeInfo(T);

		// TODO needs to match with parse.parseType
		return switch (self) {
			.string => string.typeIsValidFor(T, ti),
			.number => ti == .int or ti == .float,
			.bool   => ti == .bool,
			// TODO optional
			// TODO potentially pointer
			.object => ti == .@"struct" and !@hasDecl(T, "Slice"),
			// TODO potentially pointer
			.array  => ti == .@"struct" and @hasDecl(T, "Slice") and @typeInfo(T.Slice) == .pointer,
		};
	}

	// TODO needs to full peek for numbers to determine the difference
	pub fn determine(reader: *std.Io.Reader) !Self {
		return switch (try reader.peekByte()) {
			'"' => .string,
			'0'...'9', '+', '-' => .number,
			't', 'f' => .bool,
			'n' => .optional,
			'{' => .object,
			'[' => .array,
			else => return error.UnexpectedFirstCharDeterminingValue,
		};
	}
};

pub fn parseType(comptime T: type, alloc: std.mem.Allocator, reader: *std.Io.Reader) anyerror!T {
	return switch (@typeInfo(T)) {
		.int       =>     number.parseInt(T, reader),
		.float     =>     number.parseFloat(T, reader),
		.bool      =>     boolean.parse(reader),
		.@"union"  => |v| taggedUnion.parse(T, v, alloc, reader),
		.optional  => |v| optional.parse(v.child, alloc, reader),
		.pointer   => |v| pointer.parse(T, v, alloc, reader),
		.array     => |v| array.parse(T, v, alloc, reader),
		.@"struct" => |v| object.parseStruct(T, v, alloc, reader),
		else       =>     @compileError("json parsing of type is not supported"),
	};
}

pub fn parse(comptime T: type, alloc: std.mem.Allocator, reader: *std.Io.Reader) !T {
	// TODO reader should be buffered to be large enough to handle any field name
	try discard.all(reader, discard.whitespace);
	return parseType(T, alloc, reader);
}
