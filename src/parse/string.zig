const std = @import("std");
const ALA = std.ArrayListAligned;

pub fn typeIsValidFor(comptime T: type, comptime ti: std.builtin.Type) bool {
	return switch (ti) {
		// []u8, []const u8
		.pointer => |v| v.size == .slice and v.child == u8,
		// [x]u8, [x:y]u8
		.array => |v| v.child == u8,
		// std.ArrayList(u8)
		.@"struct" => blk: {
			if (!@hasDecl(T, "Slice")) break :blk false;

			const slice = @typeInfo(T.Slice);
			break :blk slice == .pointer and
						  (T == ALA(slice.pointer.child, null) or T == ALA(slice.pointer.child, slice.pointer.alignment)) and
						  slice.pointer.child == u8;
		},
		else => false,
	};
}

// TODO testing
pub fn discard(reader: *std.Io.Reader) !void {
	if (try reader.takeByte() != '"') return error.UnexpectedFirstCharDiscardingString;

	while (true) {
		const bytes = try reader.takeDelimiterInclusive('"');
		if (bytes.len > 1 and bytes[bytes.len - 2] == '\\') continue;
		
		return;
	}
}

pub const ParseArrayListErr = std.Io.Reader.Error || std.mem.Allocator.Error || error {
	ExpectedOpeningQuoteParsingString,
	EndOfStream,
	ReadFailed,
	StreamTooLong
};

// TODO testing
// TODO for large strings, does a larger buffer increase speed & vice versa
pub fn parseArrayList(alloc: std.mem.Allocator, reader: *std.Io.Reader) !std.ArrayList(u8) {
	if (try reader.takeByte() != '"') return error.ExpectedOpeningQuoteParsingString;

	var out = std.ArrayList(u8){};
	var n: usize = 0;
	while (true) {
		const chars = try reader.takeDelimiterInclusive('"');

		if (chars.len > 1 and chars[chars.len-2] == '\\') {
			try out.appendSlice(alloc, chars);
			n += chars.len;
			continue;
		}

		if (chars.len > 1) {
			try out.ensureTotalCapacityPrecise(alloc, n + chars.len-1);
			out.appendSliceAssumeCapacity(chars[0..chars.len-1]);
		}

		return out;
	}
}

pub const ParseSliceErr = ParseArrayListErr;

pub fn parseSlice(alloc: std.mem.Allocator, reader: *std.Io.Reader) ![]u8 {
	var out = try parseArrayList(alloc, reader);
	return out.toOwnedSlice(alloc);
}

pub fn parseArray(comptime T: type, arr: std.builtin.Type.Array, reader: *std.Io.Reader) !T {
	if (try reader.takeByte() != '"') return error.ExpectedOpeningQuoteParsingString;

	var out: T = undefined;
	var n: usize = 0;

	while (true) {
		const chars = try reader.takeDelimiterInclusive('"');

		// copy and read again if ends in \"
		if (chars.len > 1 and chars[chars.len-2] == '\\') {
			if (chars.len > out.len - n) return error.StringExceededArrayLen;
			@memmove(out[n..n+chars.len], chars);
			n += chars.len;

			continue;
		}

		// copy up to '"'
		if (chars.len > 1) {
			if (chars.len - 1 > out.len - n) return error.StringExceededArrayLen;
			@memmove(out[n..n+chars.len-1], chars[0..chars.len-1]);
			n += chars.len - 1;
		}

		// set sentinel if exists
		if (n < chars.len) if (arr.sentinel_ptr) |sentinel| {
			out[n] = @as(*const u8, @ptrCast(sentinel)).*;
		};

		return out;
	}
}

// TODO test ExpectedOpeningQuoteParsingString, StringExceededArrayLen, additional chars after closing quote
// TODO testingAllocator
test {
	const expect = std.testing.expect;

	var arena: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
	defer arena.deinit();
	const allocator = arena.allocator();

	const testStrs = [_][]const u8 {
		"\"abc123\"",
		"\"\\\"abc123\"",
		"\"abc\\\"123\"",
		"\"abc123\\\"\"",
		"\"\\\"\\\"abc123\"",
	};
	var rdr: std.Io.Reader = undefined;

	inline for (testStrs) |str| {
		const unquoted = str[1..str.len-1];

		rdr = std.Io.Reader.fixed(str);
		try expect(std.mem.eql(u8, unquoted, &(parseArray([str.len-2]u8, &rdr) catch unreachable)));

		rdr = std.Io.Reader.fixed(str);
		try expect(std.mem.eql(u8, unquoted, (parseArrayList(allocator, &rdr) catch unreachable).items));

		rdr = std.Io.Reader.fixed(str);
		try expect(std.mem.eql(u8, unquoted, parseSlice(allocator, &rdr) catch unreachable));
	}
}
