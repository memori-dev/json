const std = @import("std");
const assert = std.debug.assert;

pub const String = struct {
	const Self = @This();

	maxLen: usize = 0,
	sumLen: usize = 0,
	n: usize = 0,

	//lens: std.ArrayList(usize) = .{},
	//pub fn deinit(self: *Self, backer: *Backer) void {
		//self.lens.deinit(backer.alloc);
	//}
	//pub fn merge(self: *Self, alloc: std.mem.Allocator, toMerge: Self) AllocErr!void {
		//for (toMerge.lens.items) |v| try self.lens.append(alloc, v);
	//}
	//const ParseIntoErr = AllocErr || Self.ParseErr;
	//pub fn fromParseRes(alloc: std.mem.Allocator, len: usize) AllocErr!Self {
		//var out = Self {};
		//try out.lens.append(alloc, len);
		//return out;
	//}

	pub fn append(self: *Self, len: usize) void {
		self.maxLen = @max(self.maxLen, len);
		self.sumLen += len;
		self.n += 1;
	}

	pub fn merge(a: *Self, b: Self) void {
		a.maxLen = @max(a.maxLen, b.maxLen);
		a.sumLen += b.sumLen;
		a.n += b.n;
	}

	pub fn print(_: Self, _: TypeSet) void {
		std.debug.print("json.String", .{});
	}

	const ParseErr = error {ReadFailed, StreamTooLong, EndOfStreamParsingString};

	// success means the value was a valid string and returns its length
	pub fn parse(reader: *std.Io.Reader) Self.ParseErr!usize {
		assert((reader.takeByte() catch unreachable) == '"');

		var n: usize = 0;
		while (true) {
			const buf = try reader.takeDelimiter('"') orelse return error.EndOfStreamParsingString;
			if (buf.len == 0) break;

			if (buf[buf.len-1] == '\\') {
				n += buf.len + 1;
				continue;
			}

			n += buf.len;
			break;
		}

		return n;
	}
};
