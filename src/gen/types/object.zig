const std = @import("std");
const util = @import("../util.zig");
const assert = std.debug.assert;

pub const Object = struct {
	const Self = @This();

	var emptyNames = [_][]const u8{"Empty"};
	var empty = Self {
		.names = std.ArrayList([]const u8){.items = &Self.emptyNames, .capacity = 1},
	};

	names: std.ArrayList([]const u8) = .{},
	// field name index -> TypeInfo
	fields: std.StringArrayHashMapUnmanaged(TypeInfo) = .{},

	//fields: std.ArrayList(Field) = .{},
	// TODO this needs alloc handling
	//pub fn merge(self: *Self, backer: *Backer, toMerge: Self) !void {
		//for (toMerge.fields.items) |fieldToMerge| {
			//if (self.getField(v.name)) |f| f.type.merge(fieldToMerge.type)
			// TODO fix
			//else {
				//try toMerge.fields.append(backer.alloc, fieldToMerge);
			//}
		//}
	//}
	//pub fn deinit(self: *Self, backer: *Backer) void {
		//for (self.fields.items) |*v| v.deinit(backer);
		//self.fields.deinit(backer.alloc);
	//}
	//pub fn eql(a: Self, b: Self) bool {
		//if (a.fields.items.len != b.fields.items.len) return false;

		//for (a.fields.items) |af| {
			//const bf = b.getField(af.name) orelse return false;
			//if (!af.eql(bf)) return false;
		//}

		//for (b.fields.items) |bf| if (a.getField(bf.name) == null) return false;

		//return true;
	//}
	//pub fn getField(self: *const Self, name: []const u8) ?Field {
		//for (self.fields.items) |v| if (std.mem.eql(u8, v.name, name)) return v;
		//return null;
	//}
	//pub fn parse(backer: *Backer, reader: *std.Io.Reader) Self.ParseErr!Self {
		//assert((reader.takeByte() catch unreachable) == Self.parseFirstChar);

		//var out = Self {};
		//errdefer out.deinit(backer);

		//while (true) {
			// skip whitespace
			// then, parse name | finished parsing | UnexpectedChar
			// then, get index for name
			//try util.discard(reader, util.whitespace);
			//var fieldName: []const u8 = undefined;
			//switch (try reader.takeByte()) {
				//'"' => fieldName = try reader.takeDelimiter('"') orelse return error.EmptyObjectFieldName,
				//'}' => break,
				//else => return error.UnexpectedCharParsingObject,
			//}

			// parsed fieldName
			// skip whitespace and ':'
			//_ = try reader.discardDelimiterInclusive(':');
			//try util.discard(reader, util.whitespace);

			// get alloced name
			// then, getField, else create & append new field
			// then, merge parse
			//const name = try backer.getName(fieldName);
			//errdefer backer.deinitName(name);

			//var field = out.getField(name) orelse blk: {
				//const t = try backer.newType();
				//errdefer backer.deinitType(t);

				//const f = Field {
					//.name = name,
					//.type = t,
				//};

				//try out.fields.append(backer.alloc, f);

				//break :blk f;
			//};

			//try Type.parseInto(field.type, backer, reader);

			// parsed field
			// skip whitespace
			// then, check if finished parsing or UnexpectedChar
			//try util.discard(reader, util.whitespace);
			//switch (try reader.takeByte()) {
				//',' => continue,
				//'}' => break,
				//else => return error.UnexpectedCharParsingObject,
			//}
		//}

		//return out;
	//}

	pub fn isEmpty(self: Self) bool {
		return self.fields.count() == 0;
	}

	pub fn referencesObject(self: *Self, obj: *Self) bool {
		var iter = self.fields.iterator();
		while (iter.next()) |v| if (v.value_ptr.referencesObject(obj)) return true;
		return false;
	}

	pub fn removeObjRef(self: *Self, alloc: std.mem.Allocator, obj: *Object) void {
		const slice = self.fields.entries.slice();
		const values = slice.items(.value).ptr;
		var len = slice.len;

		var i: usize = 0;
		while (i < len) {
			values[i].removeObjRef(obj);

			// remove field if TypeInfo is empty
			if (values[i].activeTypeCount() == 0) {
				values[i].deinit(alloc);
				self.fields.orderedRemoveAt(i);
				len -= 1;
			}
			else i += 1;
		}
	}

	pub fn appendName(self: *Self, alloc: std.mem.Allocator, typeSet: *TypeSet, name: []const u8) !void {
		if (indexOfString(self.names.items, name) != null) return;
		const backedName = try typeSet.getBackedName(alloc, name);
		try self.names.append(alloc, backedName);
	}

	pub fn debugPrint(self: Self, typeSet: TypeSet) void {
		std.debug.print("names: \n", .{});
		var ni = self.names.iterator();
		while (ni.next()) |v| std.debug.print("\t\"{s}\"\n", .{typeSet.names.items[v.key_ptr.*]});

		std.debug.print("fields:\n", .{});
		var fi = self.fields.iterator();
		while (fi.next()) |v| {
			std.debug.print("\t\"{s}\"\n", .{typeSet.names.items[v.key_ptr.*]});
			v.value_ptr.*.print();
		}
	}

	pub fn print(self: *Self, typeSet: TypeSet) void {
		std.debug.print("const ", .{});
		typeSet.printRefName(self);
		std.debug.print(" = struct {{\n", .{});

		var fi = self.fields.iterator();
		while (fi.next()) |v| {
			std.debug.print("\t{s}: ", .{v.key_ptr.*});
			v.value_ptr.*.print(typeSet);
			std.debug.print(",\n", .{});
		}

		std.debug.print("}};\n", .{});
	}

	pub fn merge(self: *Self, alloc: std.mem.Allocator, typeSet: *TypeSet, obj: *Self) !void {
		// merge names
		for (obj.names.items) |name| try self.appendName(alloc, typeSet, name);

		// check for new optionals
		{
			var iter = self.fields.iterator();
			while (iter.next()) |field| if (!obj.fields.contains(field.key_ptr.*)) {
				if (field.value_ptr.*.optional == null) field.value_ptr.*.optional = .{};
				field.value_ptr.*.optional.?.hasOmitted = true;
			};
		}

		// merge fields
		var fIter = obj.fields.iterator();
		while (fIter.next()) |ti| {
			// check if optional
			if (!self.fields.contains(ti.key_ptr.*)) try self.fields.put(alloc, ti.key_ptr.*, .{
				.optional = .{.hasOmitted = true},
			});
			try self.fields.getPtr(ti.key_ptr.*).?.merge(alloc, ti.value_ptr.*);
		}
	}

	pub fn deinit(self: *Self, alloc: std.mem.Allocator) void {
		if (self == &Self.empty) return;
		
		var iter = self.fields.iterator();
		while (iter.next()) |v| v.value_ptr.deinit(alloc);
		self.fields.clearAndFree(alloc);

		self.names.deinit(alloc);

		alloc.destroy(self);
	}

	const ParseErr = PeekMaxErr || std.Io.Reader.Error || JsonType.DetermineErr || Array.ParseErr || Number.ParseErr || String.ParseErr || Bool.ParseErr || Optional.ParseErr || std.mem.Allocator.Error || error {EmptyObjectFieldName, UnexpectedCharParsingObject, UnexpectedCharParsingArray, IncompatibleKeyTypes};

	pub fn parse(alloc: std.mem.Allocator, reader: *std.Io.Reader, typeSet: *TypeSet, name: ?[]const u8) Self.ParseErr!*Self {
		assert((reader.takeByte() catch unreachable) == '{');

		const out = try alloc.create(Self);
		errdefer out.deinit(alloc);

		out.* = .{};
		if (name) |v| try out.appendName(alloc, typeSet, v);

		while (true) {
			// skip whitespace
			// then, parse name | finished parsing | UnexpectedChar
			// then, get index for name
			try discard(reader, whitespace);
			var fieldName: []const u8 = undefined;
			switch (try reader.takeByte()) {
				'"' => fieldName = try reader.takeDelimiter('"') orelse return error.EmptyObjectFieldName,
				'}' => break,
				else => return error.UnexpectedCharParsingObject,
			}
			const backedFieldName = try typeSet.getBackedName(alloc, fieldName);

			// parsed fieldName
			// skip whitespace and ':'
			_ = try reader.discardDelimiterInclusive(':');
			try discard(reader, whitespace);

			// parse and add field
			if (!out.fields.contains(backedFieldName)) try out.fields.put(alloc, backedFieldName, .{});
			const field = out.fields.getPtr(backedFieldName) orelse unreachable;
			try parseIntoTypeInfo(alloc, reader, typeSet, field, backedFieldName);

			// parsed field
			// skip whitespace
			// then, check if finished parsing or UnexpectedChar
			try discard(reader, whitespace);
			switch (try reader.takeByte()) {
				',' => continue,
				'}' => break,
				else => return error.UnexpectedCharParsingObject,
			}
		}

		// check if empty
		if (out.isEmpty()) {
			if (!typeSet.hasObject(&Self.empty)) try typeSet.objects.append(alloc, &Self.empty);
			out.deinit(alloc);
			return &Self.empty;
		}

		// check if already exists and merge
		if (typeSet.hasEqualObject(out)) |obj| {
			try obj.merge(alloc, typeSet, out);
			out.deinit(alloc);
			return obj;
		}

		try typeSet.objects.append(alloc, out);
		return out;
	}
};
