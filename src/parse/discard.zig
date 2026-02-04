const std = @import("std");
const string = @import("./string.zig");

pub const whitespace = " \t\n\r";

pub fn all(reader: *std.Io.Reader, bytes: []const u8) !void {
	while (std.mem.indexOfScalar(u8, bytes, try reader.peekByte()) != null) reader.toss(1);
}

pub fn upTo(reader: *std.Io.Reader, bytes: []const u8) !void {
	while (std.mem.indexOfScalar(u8, bytes, try reader.peekByte()) == null) reader.toss(1);
}

pub fn embeddable(comptime open: u8, comptime close: u8, reader: *std.Io.Reader) !void {
	if (try reader.takeByte() != open) return error.UnexpectedFirstCharDiscardingEmbeddable;

	var depth: u16 = 1;
	while (true) switch (try reader.peekByte()) {
		'"' => try string.discard(reader),
		open => {
			depth += 1;
			reader.toss(1);
		},
		close => {
			depth -= 1;
			reader.toss(1);
			if (depth == 0) return;
		},
		else => reader.toss(1),
	};
}
