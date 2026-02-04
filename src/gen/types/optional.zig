const std = @import("std");
const assert = std.debug.assert;

pub const Optional = struct {
	const Self = @This();

	hasNull: bool = false,
	hasOmitted: bool = false,

	pub fn merge(a: *Self, b: Self) void {
		a.hasNull = a.hasNull or b.hasNull;
		a.hasOmitted = a.hasOmitted or b.hasOmitted;
	}

	const ParseErr = std.Io.Reader.Error || error { UnexpectedCharParsingNull };

	pub fn parse(reader: *std.Io.Reader) Self.ParseErr!void {
		assert((reader.takeByte() catch unreachable) == 'n');
		if (!std.mem.eql(u8, "ull", try reader.take(3))) return error.UnexpectedCharParsingNull;
	}
};
