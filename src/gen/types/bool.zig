const std = @import("std");

pub const Bool = struct {
	const Self = @This();

	hasTrue:  bool = false,
	hasFalse: bool = false,

	pub fn append(self: *Self, v: bool) void {
		if (v) self.hasTrue = true else self.hasFalse = true;
	}

	pub fn merge(a: *Self, b: Self) void {
		a.hasTrue = a.hasTrue or b.hasTrue;
		a.hasFalse = a.hasFalse or b.hasFalse;
	}

	const ParseErr = std.Io.Reader.Error || error {UnexpectedCharParsingTrue, UnexpectedCharParsingFalse, UnexpectedCharParsingBool};

	pub fn print(_: Self, _: TypeSet) void {
		std.debug.print("bool", .{});
	}

	pub fn parse(reader: *std.Io.Reader) Self.ParseErr!bool {
		switch (try reader.takeByte()) {
			't' => {
				if (!std.mem.eql(u8, "rue", try reader.take(3))) return error.UnexpectedCharParsingTrue;
				return true;
			},
			'f' => {
				if (!std.mem.eql(u8, "alse", try reader.take(4))) return error.UnexpectedCharParsingFalse;
				return false;
			},
			else => return error.UnexpectedCharParsingBool,
		}
	}

	//pub fn parseInto(reader: *std.Io.Reader, typeInfo: *TypeInfo) Self.ParseErr!void {
		//const v = try Self.parse(reader);
		//if (typeInfo.bool == null) typeInfo.bool = .{};
		//if (v) typeInfo.bool.?.hasTrue = true
		//else typeInfo.bool.?.hasFalse = true;
	//}

	pub fn fromParseRes(val: bool) Self {
		return .{
			.hasTrue = val,
			.hasFalse = !val,
		};
	}
};
