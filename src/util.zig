const std = @import("std");

pub const whitespace = " \t\n\r";

pub fn indexOfString(haystack: []const []const u8, needle: []const u8) ?usize {
	for (haystack, 0..) |v, i| if (std.mem.eql(u8, v, needle)) return i;
	return null;
}

// TODO if peek reaches EOF, then bufferedLen is the remaining
pub fn firstIndexOf(buf: []const u8, scalars: []const u8) ?usize {
	for (buf, 0..) |b, i| if (std.mem.indexOfScalar(u8, scalars, b) != null) return i;
	return null;
}

pub fn discard(reader: *std.Io.Reader, scalars: []const u8) PeekMaxErr!void {
	while (true) {
		const buf = try peekMax(reader, 4);
		for (buf, 0..) |b, i| if (std.mem.indexOfScalar(u8, scalars, b) == null) {
			reader.toss(i);
			return;
		};

		reader.toss(buf.len);
	}
}

pub const PeekMaxErr = error { ReadFailed, Empty };

pub fn peekMax(reader: *std.Io.Reader, n: usize) PeekMaxErr![]const u8 {
	return reader.peek(n) catch |err| switch (err) {
		error.EndOfStream => {
			const bufLen = reader.bufferedLen();
			if (bufLen == 0) return error.Empty;
			return reader.peek(bufLen) catch |err2| switch (err2) {
				error.EndOfStream => unreachable,
				error.ReadFailed => return error.ReadFailed,
			};
		},
		error.ReadFailed => return error.ReadFailed,
	};
}
