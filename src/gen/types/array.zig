const std = @import("std");
const util = @import("../../util.zig");
const assert = std.debug.assert;

pub const Array = struct {
	const Self = @This();

	types: *TypeInfo,

	//type: *Type,
	//pub fn deinit(self: *Self, backer: *Backer) void {
		//self.type.deinit(alloc);
		//alloc.destroy(self.type);
	//}
	//pub fn eql(a: Self, b: Self) bool {
		//return a.type.eql(b.type);
	//}
	//const ParseErr = util.PeekMaxErr || std.mem.Allocator.Error || std.Io.Reader.Error || Types.DetermineErr || Number.ParseErr || String.ParseErr || Bool.ParseErr || Optional.ParseErr || error {UnexpectedCharParsingArray, EmptyObjectFieldName, UnexpectedCharParsingObject, IncompatibleKeyTypes};
	//pub fn parse(backer: *Backer, reader: *std.Io.Reader) Self.ParseErr!Self {
		//assert((reader.takeByte() catch unreachable) == Self.parseFirstChar);

		//var out = Array {.type = backer.newType()};
		//errdefer backer.deinitType(out.type);

		//while (true) {
			// skip whitespace
			// then, check if finished parsing
			//try util.discard(reader, util.whitespace);
			//if ((try reader.peekByte()) == Self.parseLastChar) {
				//reader.toss(1);
				//break;
			//}

			// parse
			//try Type.parseInto(out.type, backer, reader);

			// skip whitespace
			// then, check if finished parsing | UnexpectedChar
			//try util.discard(reader, util.whitespace);
			//switch (try reader.takeByte()) {
				//',' => continue,
				//']' => break,
				//else => return error.UnexpectedCharParsingArray,
			//}
		//}

		//return out;
	//}

	pub fn print(self: Self, typeSet: TypeSet) void {
		std.debug.print("std.ArrayList(", .{});
		self.types.print(typeSet);
		std.debug.print(")", .{});
	}

	pub fn deinit(self: *Self, alloc: std.mem.Allocator) void {
		self.types.deinit(alloc);
		alloc.destroy(self.types);
	}

	const ParseErr = util.PeekMaxErr || std.mem.Allocator.Error || std.Io.Reader.Error || JsonType.DetermineErr || Number.ParseErr || String.ParseErr || Bool.ParseErr || Optional.ParseErr || error {UnexpectedCharParsingArray, EmptyObjectFieldName, UnexpectedCharParsingObject, IncompatibleKeyTypes, UnknownArrayType};

	pub fn parse(alloc: std.mem.Allocator, reader: *std.Io.Reader, typeSet: *TypeSet, name: ?[]const u8) Self.ParseErr!Array {
		assert((reader.takeByte() catch unreachable) == '[');

		var out = Array {.types = try alloc.create(TypeInfo)};
		errdefer out.deinit(alloc);
		out.types.* = .{};

		while (true) {
			// skip whitespace
			// then, check if finished parsing
			try discard(reader, whitespace);
			if ((try reader.peekByte()) == ']') {
				reader.toss(1);
				break;
			}

			// parse
			try parseIntoTypeInfo(alloc, reader, typeSet, out.types, name);

			// skip whitespace
			// then, check if finished parsing | UnexpectedChar
			try discard(reader, whitespace);
			switch (try reader.takeByte()) {
				',' => continue,
				']' => break,
				else => return error.UnexpectedCharParsingArray,
			}
		}

		// return an error if the array has no TypeInfo
		if (out.types.activeTypeCount() == 0) return error.UnknownArrayType;

		return out;
	}

	pub fn merge(self: *Self, alloc: std.mem.Allocator, array: Self) error{OutOfMemory, IncompatibleKeyTypes}!void {
		try self.types.merge(alloc, array.types.*);
	}
};
