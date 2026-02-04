const std = @import("std");
const ALA = std.ArrayListAligned;

const discard   = @import("./discard.zig");
const parseType = @import("./parse.zig").parseType;
const string    = @import("./string.zig");

// TODO attempt peek delimiter ']' to count ',' & ensure only 1 ']' and prealloc?
// @typeInfo(std.ArrayList(u8).Slice).pointer
//// { .size = .slice, .is_const = false, .is_volatile = false, .alignment = 1, .address_space = .generic, .child = u8, .is_allowzero = false, .sentinel_ptr = null }
pub fn parseArrayList(comptime T: type, alloc: std.mem.Allocator, reader: *std.Io.Reader) !T {
	if (try reader.takeByte() != '[') return error.IncorrectStartingByteParsingArray;

	if (!@hasDecl(T, "Slice") or @typeInfo(T.Slice) != .pointer) @compileError("received a type that is not an ArrayList");
	const pointerTi = @typeInfo(T.Slice).pointer;
	if (T != ALA(pointerTi.child, null) and T != ALA(pointerTi.child, pointerTi.alignment)) @compileError("received a type that is not an ArrayList");

	var out = T {};
	while (true) {
		try discard.all(reader, discard.whitespace);
		if (try reader.peekByte() == ']') {
			reader.toss(1);
			return out;
		}
		
		try out.append(alloc, try parseType(pointerTi.child, alloc, reader));
		
		try discard.all(reader, discard.whitespace);
		switch (try reader.takeByte()) {
			']' => return out,
			',' => continue,
			else => return error.UnexpectedCharParsingArrayElem,
		}
	}
}

fn parseNonString(comptime T: type, ti: std.builtin.Type.Array, alloc: std.mem.Allocator, reader: *std.Io.Reader) !T {
	if (try reader.takeByte() != '[') return error.IncorrectStartingByteParsingArray;

	var out: T = undefined;
	var n: usize = 0;
	while (true) {
		try discard.all(reader, discard.whitespace);
		if (try reader.peekByte() == ']') {
			reader.toss(1);
			return out;
		}
		
		if (n >= out.len) return error.ParsedLenExceededArrayLen;
		out[n] = try parseType(ti.child, alloc, reader);
		n += 1;
		
		try discard.all(reader, discard.whitespace);
		switch (try reader.takeByte()) {
			']' => return out,
			',' => continue,
			else => return error.UnexpectedCharParsingArrayElem,
		}
	}
}

// below data generated on v0.16.0
// @typeInfo([32]u8)   -> .{ .array = .{ .len = 32, .child = u8, .sentinel_ptr = null } }
// @typeInfo([32:0]u8) -> .{ .array = .{ .len = 32, .child = u8, .sentinel_ptr = anyopaque@11a9fcb } }
pub fn parse(comptime T: type, arr: std.builtin.Type.Array, alloc: std.mem.Allocator, reader: *std.Io.Reader) !T {
	return switch (try reader.peekByte()) {
		'"'  => if (arr.child == u8) string.parseArray(T, arr, reader) else error.ExpectedArrayu8ForString,
		'['  => parseNonString(T, arr, alloc, reader),
		else => error.UnexpectedCharParsingArray,
	};
}
