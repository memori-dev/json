const std = @import("std");
const parseType = @import("./parse.zig").parseType;
const Type      = @import("./parse.zig").Type;

// TODO enforce that all fields are unique types (do this @ comptime in the parse.zig parse fn?)
pub fn parse(comptime T: type, unionTi: std.builtin.Type.Union, alloc: std.mem.Allocator, reader: *std.Io.Reader) !T {
	if (unionTi.tag_type != null) @compileError("json parsing of untagged union is not supported");

	const determinedType = try Type.determine(reader);
	inline for (unionTi.fields) |f| {
		if (determinedType.matches(f.type)) return @unionInit(T, f.name, try parseType(f.type, alloc, reader));
	}

	return error.DeterminedTypeDidNotMatchAnyUnionFields;
}
