const std = @import("std");
const ALA = std.ArrayListAligned;

const array     = @import("./array.zig");
const discard   = @import("./discard.zig");
const parseType = @import("./parse.zig").parseType;
const Type      = @import("./parse.zig").Type;
const string    = @import("./string.zig");

// TODO comptime assert that hashmaps are string -> valid type
pub fn parse(comptime T: type, alloc: std.mem.Allocator, reader: *std.Io.Reader) !T {
	if (try reader.takeByte() != '{') return error.IncorrectStartingByteParsingObject;

	var out: T = undefined;
	const fields = std.meta.fields(T);

	// init hashmaps
	inline for (fields) |f| if (@typeInfo(f.type) == .@"struct" and @hasDecl(f.type, "KV")) {
		@field(out, f.name) = .{};
	};

	// init optionals
	inline for (fields) |f| if (@typeInfo(f.type) == .optional) {
		@field(out, f.name) = null;
	};

	loop: while (true) switch (try reader.takeByte()) {
		// TODO replace w discard whitespace
		' ', '\t', '\n', '\r' => continue,
		'"' => {
			// TODO validate name (first char is a-zA-Z) (remaining are do not contain invalid)
			const name = try reader.takeDelimiter('"') orelse return error.EmptyObjectFieldName;

			// jump to value
			try discard.all(reader, discard.whitespace);
			if (try reader.takeByte() != ':') return error.ExpectedColonParsingObjectField;
			try discard.all(reader, discard.whitespace);

			// parse field
			inline for (fields) |f| if (std.mem.eql(u8, name, f.name)) {
				@field(out, f.name) = try parseType(f.type, alloc, reader);

				try discard.all(reader, discard.whitespace);
				switch (try reader.takeByte()) {
					'}' => return out,
					',' => continue :loop,
					else => return error.UnexpectedCharParsingObjectField,
				}
			};

			// TODO handle optionals?
			// TODO parse first instead of Type.determine?
			// attempt matching to a hashmap
			const determinedType = try Type.determine(reader);
			inline for (fields) |f| if (@typeInfo(f.type) == .@"struct" and @hasDecl(f.type, "KV")) {
				const keyType = @typeInfo(f.type.KV).@"struct".fields[1].type;
				if (determinedType.matches(keyType)) {
					try @field(out, f.name).put(alloc, try alloc.dupe(u8, name), try parseType(@typeInfo(f.type.KV).@"struct".fields[1].type, alloc, reader));

					try discard.all(reader, discard.whitespace);
					switch (try reader.takeByte()) {
						'}' => return out,
						',' => continue :loop,
						else => return error.UnexpectedCharParsingObjectField,
					}
				}
			};

			// field not found - discard data
			// TODO clean up
			switch (try reader.peekByte()) {
				'{'  => try discard.embeddable('{', '}', reader),
				'['  => try discard.embeddable('[', ']', reader),
				'"'  => try string.discard(reader),
				// TODO should probably include other important chars
				else => try discard.upTo(reader, "},"),
			}

			try discard.all(reader, discard.whitespace);
			switch (try reader.takeByte()) {
				'}' => return out,
				',' => continue :loop,
				else => return error.UnexpectedCharParsingObjectField,
			}
		},
		'}' => return out,
		else => return error.UnexpectedCharParsingObject,
	};
}

pub fn typeIsArrayList(comptime T: type) bool {
	if (!@hasDecl(T, "Slice")) return false;
	const slice = @typeInfo(T.Slice);
	return slice == .pointer and T == ALA(slice.pointer.child, null) or T == ALA(slice.pointer.child, slice.pointer.alignment);
}

pub fn parseStruct(comptime T: type, structTi: std.builtin.Type.Struct, alloc: std.mem.Allocator, reader: *std.Io.Reader) !T {
	// TODO consider adding support
	comptime if (structTi.is_tuple) @compileError("json parsing of tuples is not supported");

	if (comptime typeIsArrayList(T)) return switch (try reader.peekByte()) {
		'"'  => if (@typeInfo(T.Slice).pointer.child == u8) string.parseArrayList(alloc, reader) else error.ExpectedArrayListu8ForString,
		'['  => array.parseArrayList(T, alloc, reader),
		else => error.UnexpectedCharParsingStringOrArray,
	};

	return parse(T, alloc, reader);
}

test {
	const ObjA = struct {
		a: u8,
	};

	const ObjAB = union(enum) {
		a: u8,
		b: bool,
	};

	_ = struct {
		hmUsize: std.StringArrayHashMapUnmanaged(usize),
		hmStr: std.StringArrayHashMapUnmanaged([]const u8),
		hmBool: std.StringArrayHashMapUnmanaged(bool),
		hmObjA: std.StringArrayHashMapUnmanaged(ObjA),
		hmByteArr: std.StringArrayHashMapUnmanaged(std.ArrayList(u8)),
		objAB: ObjAB,
	};

	//fn testHmCollisions(alloc: std.mem.Allocator) !void {
		//var reader = std.Io.Reader.fixed(
			//\\ {
			//\\    "a": 1,
			//\\    "b": 2,
			//\\    "c": 3,
			//\\    "d": "hmString",
			//\\    "e": false,
			//\\    "f": {"a": 4},
			//\\    "g": [5,6,7,8],
			//\\    "h": 9,
			//\\ }
		//);

		//_ = try parse(Container, alloc, &reader);
	//}
}
