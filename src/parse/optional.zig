const std = @import("std");
const parseType = @import("./parse.zig").parseType;

pub fn parse(comptime Child: type, alloc: std.mem.Allocator, reader: *std.Io.Reader) !?Child {
	if (std.mem.eql(u8, try reader.peek(4), "null")) {
		reader.toss(4);
		return null;
	}

	return try parseType(Child, alloc, reader);
}
