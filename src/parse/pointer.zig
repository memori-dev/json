const std = @import("std");

const array     = @import("./array.zig");
const parseType = @import("./parse.zig").parseType;
const string    = @import("./string.zig");

// below data generated on v0.16.0
// @typeInfo([]u8)    -> .{ .pointer = .{ .size = .slice, .is_const = false, .is_volatile = false, .alignment = 1, .address_space = .generic, .child = u8,    .is_allowzero = false, .sentinel_ptr = null } }
// @typeInfo([]*u8)   -> .{ .pointer = .{ .size = .slice, .is_const = false, .is_volatile = false, .alignment = 8, .address_space = .generic, .child = *u8,   .is_allowzero = false, .sentinel_ptr = null } }
// @typeInfo([][]u8)  -> .{ .pointer = .{ .size = .slice, .is_const = false, .is_volatile = false, .alignment = 8, .address_space = .generic, .child = []u8,  .is_allowzero = false, .sentinel_ptr = null } }
// @typeInfo([][]*u8) -> .{ .pointer = .{ .size = .slice, .is_const = false, .is_volatile = false, .alignment = 8, .address_space = .generic, .child = []*u8, .is_allowzero = false, .sentinel_ptr = null } }
pub fn parseSlice(comptime T: type, ptr: std.builtin.Type.Pointer, alloc: std.mem.Allocator, reader: *std.Io.Reader) !T {
	switch (try reader.peekByte()) {
		'"'  => return if (ptr.child == u8) string.parseSlice(alloc, reader) else error.ExpectedSliceu8ForString,
		'['  => {
			var al = try array.parseArrayList(std.ArrayList(ptr.child), alloc, reader);
			return al.toOwnedSlice(alloc);
		},
		else => return error.UnexpectedCharParsingArray,
	}
}

pub fn parse(comptime T: type, ptr: std.builtin.Type.Pointer, alloc: std.mem.Allocator, reader: *std.Io.Reader) !T {
	switch (ptr.size) {
		// below data generated on v0.16.0
		// @typeInfo(*struct{})    -> .{ .pointer = .{ .size = .one, .is_const = false, .is_volatile = false, .alignment = 1, .address_space = .generic, .child = parse.main__struct_24899,  .is_allowzero = false, .sentinel_ptr = null } }
		// @typeInfo(**struct{})   -> .{ .pointer = .{ .size = .one, .is_const = false, .is_volatile = false, .alignment = 8, .address_space = .generic, .child = *parse.main__struct_24908, .is_allowzero = false, .sentinel_ptr = null } }
		// @typeInfo(*[8]u8)       -> .{ .pointer = .{ .size = .one, .is_const = false, .is_volatile = false, .alignment = 1, .address_space = .generic, .child = [8]u8,                     .is_allowzero = false, .sentinel_ptr = null } }
		// @typeInfo(**[8]u8)      -> .{ .pointer = .{ .size = .one, .is_const = false, .is_volatile = false, .alignment = 8, .address_space = .generic, .child = *[8]u8,                    .is_allowzero = false, .sentinel_ptr = null } }
		// @typeInfo(*[]const u8)  -> .{ .pointer = .{ .size = .one, .is_const = false, .is_volatile = false, .alignment = 8, .address_space = .generic, .child = []const u8,                .is_allowzero = false, .sentinel_ptr = null } }
		// @typeInfo(**[]const u8) -> .{ .pointer = .{ .size = .one, .is_const = false, .is_volatile = false, .alignment = 8, .address_space = .generic, .child = *[]const u8,               .is_allowzero = false, .sentinel_ptr = null } }
		//
		// should handle any length chain of pointers
		.one   => {
			const out = try alloc.create(ptr.child);
			errdefer alloc.destroy(out);

			out.* = try parseType(ptr.child, alloc, reader);
			return out;
		},
		
		.slice => return parseSlice(T, ptr, alloc, reader),

		// TODO consider adding support. from what I can tell it's just a slice w/ BYO length
		// @typeInfo([*]u8) -> .{ .pointer = .{ .size = .many, .is_const = false, .is_volatile = false, .alignment = 1, .address_space = .generic, .child = u8, .is_allowzero = false, .sentinel_ptr = null } }
		.many  => @compileError("json parsing of many-item pointers is not supported"),

		// TODO consider adding support
		// @typeInfo([*c]u8) -> .{ .pointer = .{ .size = .c, .is_const = false, .is_volatile = false, .alignment = 1, .address_space = .generic, .child = u8, .is_allowzero = true, .sentinel_ptr = null } }
		.c     => @compileError("json parsing of c pointers is not supported"),
	}
}

test {
	const expect = std.testing.expect;

	var arena: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
	defer arena.deinit();
	const alloc = arena.allocator();

	// pointer chain
	{
		const T = bool;
		const str = "true";
		const val: T = true;
		var rdr: std.Io.Reader = undefined;

		rdr = std.Io.Reader.fixed(str);
		try expect(val == (parse(*T, @typeInfo(*T).pointer, alloc, &rdr) catch unreachable).*);

		rdr = std.Io.Reader.fixed(str);
		try expect(val == (parse(**T, @typeInfo(**T).pointer, alloc, &rdr) catch unreachable).*.*);

		rdr = std.Io.Reader.fixed(str);
		try expect(val == (parse(***T, @typeInfo(***T).pointer, alloc, &rdr) catch unreachable).*.*.*);

		rdr = std.Io.Reader.fixed(str);
		try expect(val == (parse(****T, @typeInfo(****T).pointer, alloc, &rdr) catch unreachable).*.*.*.*);
	}

	// pointer to slice - *[]
	// pointer to array - *[x]
	{
		var rdr: std.Io.Reader = undefined;

		const arr = "[1,2,3]";
		const arrVal = [_]u8 {1,2,3};
		rdr = std.Io.Reader.fixed(arr);
		try expect(
			std.mem.eql(u8, &arrVal, (parse(*[]u8, @typeInfo(*[]u8).pointer, alloc, &rdr) catch unreachable).*)
		);
		rdr = std.Io.Reader.fixed(arr);
		try expect(
			std.mem.eql(u8, &arrVal, &(parse(*[3]u8, @typeInfo(*[3]u8).pointer, alloc, &rdr) catch unreachable).*)
		);

		const str = "\"123\"";
		const strVal = "123";
		rdr = std.Io.Reader.fixed(str);
		try expect(
			std.mem.eql(u8, strVal, (parse(*[]u8, @typeInfo(*[]u8).pointer, alloc, &rdr) catch unreachable).*)
		);
		rdr = std.Io.Reader.fixed(str);
		try expect(
			std.mem.eql(u8, strVal, &(parse(*[3]u8, @typeInfo(*[3]u8).pointer, alloc, &rdr) catch unreachable).*)
		);
	}
}
