const std = @import("std");

pub const HashMapKey = union(enum) {
	string: String,
	number: Number,
};

pub const HashMap = struct {
	const Self = @This();

	key: HashMapKey,
	value: *TypeInfo,

	pub fn init(alloc: std.mem.Allocator, key: HashMapKey) !Self {
		var out = Self {
			.key = key,
			.value = try alloc.create(TypeInfo),
		};

		out.value.* = .{};

		return out;
	}

	pub fn deinit(self: *Self, alloc: std.mem.Allocator) void {
		self.value.deinit(alloc);
		alloc.destroy(self.value);
	}

	pub fn print(self: Self, typeSet: TypeSet) void {
		std.debug.print("std.", .{});
		switch (self.key) {
			.string => std.debug.print("StringHashMapUnmanaged(", .{}),
			.number => |v| {
				std.debug.print("AutoHashMapUnmanaged(", .{});
				v.print(typeSet);
				std.debug.print(", ", .{});
			},
		}

		self.value.*.print(typeSet);
		std.debug.print(")", .{});
	}

	const MergeErr = std.mem.Allocator.Error || error{IncompatibleKeyTypes};

	pub fn merge(a: *Self, alloc: std.mem.Allocator, b: Self) Self.MergeErr!void {
		if (
			(a.key == .string) != (b.key == .string) or
			(a.key == .number) != (b.key == .number)
		) return error.IncompatibleKeyTypes;

		try a.value.merge(alloc, b.value.*);
	}
};

pub const TypeInfo = struct {
	const Self = @This();
	const optionalTypeFieldNames = [_][]const u8 {"string", "number", "bool", "array", "hashmap"};

	string:   ?String   = null,
	number:   ?Number   = null,
	bool:     ?Bool     = null,
	optional: ?Optional = null,
	array:    ?Array    = null,
	hashmap:  ?HashMap  = null,
	objRefs:   std.ArrayList(*Object) = .{},

	pub fn appendObjRef(self: *Self, alloc: std.mem.Allocator, obj: *Object) !void {
		for (self.objRefs.items) |v| if (v == obj) return;
		try self.objRefs.append(alloc, obj);
	}

	pub fn referencesObject(self: *Self, obj: *Object) bool {
		if (std.mem.indexOfScalar(*Object, self.objRefs.items, obj) != null) return true;
		for (self.objRefs.items) |v| if (v.referencesObject(obj)) return true;
		if (self.array) |v| if (v.types.referencesObject(obj)) return true;
		if (self.hashmap) |v| if (v.value.referencesObject(obj)) return true;

		return false;
	}

	pub fn removeObjRef(self: *Self, obj: *Object) void {
		if (self.array) |v| v.types.removeObjRef(obj);
		if (self.hashmap) |v| v.value.removeObjRef(obj);

		while (std.mem.indexOfScalar(*Object, self.objRefs.items, obj)) |i| _ = self.objRefs.orderedRemove(i);
	}

	pub fn activeTypeCount(self: Self) usize {
		var activeCount: usize = 0;
		inline for (Self.optionalTypeFieldNames) |v| if (@field(self, v) != null) {
			activeCount += 1;
		};
		activeCount += self.objRefs.items.len;
		return activeCount;
	}

	pub fn debugPrint(self: Self) void {
		if (self.string)   |v| std.debug.print("\t\t\tstring {any}\n", .{v});
		if (self.number)   |v| std.debug.print("\t\t\tnumber {any}\n", .{v});
		if (self.bool)     |v| std.debug.print("\t\t\tbool {any}\n", .{v});
		if (self.optional) |v| std.debug.print("\t\t\toptional {any}\n", .{v});
		if (self.hashmap)  |v| std.debug.print("\t\t\thashmap {any}\n", .{v});
		if (self.array)    |v| std.debug.print("\t\t\tarray {any}\n", .{v});

		if (self.objRefs.count() > 0) std.debug.print("\t\t\tobj refs\n", .{});
		var iter = self.objRefs.iterator();
		while (iter.next()) |v| std.debug.print("\t\t\t\t{any}\n", .{v.key_ptr.*});
	}

	pub fn printMultipleActive(self: Self, typeSet: TypeSet) void {
		std.debug.print("union(enum) {{\n", .{});
		inline for (Self.optionalTypeFieldNames) |v| {
			const field = @field(self, v);
			if (field != null) {
				std.debug.print("\t\t{s}: ", .{v});
				field.?.print(typeSet);
				std.debug.print(",\n", .{});
			}
		}

		for (self.objRefs.items) |v| {
			std.debug.print("\t\t{s}: ", .{v.names.items[0]});
			typeSet.printRefName(v);
			std.debug.print(",\n", .{});
		}

		std.debug.print("\t}}", .{});
	}

	pub fn print(self: Self, typeSet: TypeSet) void {
		if (self.optional != null) std.debug.print("?", .{});

		const count = self.activeTypeCount();
		if (count == 0) {
			std.debug.print("any", .{});
			return;
		}

		if (count > 1) {
			self.printMultipleActive(typeSet);
			return;
		}

		inline for (Self.optionalTypeFieldNames) |v| {
			const field = @field(self, v);
			if (field != null) {
				field.?.print(typeSet);
				return;
			}
		}

		typeSet.printRefName(self.objRefs.items[0]);
	}

	pub fn merge(a: *Self, alloc: std.mem.Allocator, b: Self) !void {
		if (b.string) |bStr| {
			if (a.string) |*aStr| aStr.merge(bStr)
			else a.string = bStr;
		}

		if (b.number) |bNum| {
			if (a.number) |*aNum| aNum.merge(bNum)
			else a.number = bNum;
		}

		if (b.bool) |bBo| {
			if (a.bool) |*aBo| aBo.merge(bBo)
			else a.bool = bBo;
		}

		if (b.optional) |bOpt| {
			if (a.optional) |*aOpt| aOpt.merge(bOpt)
			else a.optional = bOpt;
		}

		if (b.array) |bArr| {
			if (a.array == null) {
				a.array = .{.types = try alloc.create(TypeInfo)};
				a.array.?.types.* = .{};
			}
			try a.array.?.merge(alloc, bArr);
		}

		if (b.hashmap) |bHM| {
			if (a.hashmap) |*aHM| try aHM.merge(alloc, bHM)
			else {
				a.hashmap = .{.key = bHM.key, .value = try alloc.create(TypeInfo)};
				a.hashmap.?.value.* = .{};
				try a.hashmap.?.value.merge(alloc, bHM.value.*);
			}
		}

		for (b.objRefs.items) |v| try a.appendObjRef(alloc, v);
	}

	pub fn replaceObjRef(self: *Self, typeSet: TypeSet, old: *Object, new: *Object) void {
		if (self.array) |v| v.types.replaceObjRef(typeSet, old, new);
		if (self.hashmap) |v| v.value.replaceObjRef(typeSet, old, new);

		var i: usize = 0;
		while (i < self.objRefs.items.len) {
			if (self.objRefs.items[i] != old) {
				i += 1;
				continue;
			}

			// remove old ref if new ref is already present (do not increment)
			if (std.mem.indexOfScalar(*Object, self.objRefs.items, new) != null) {
				_ = self.objRefs.orderedRemove(i);
				continue;
			}

			self.objRefs.items[i] = new;
			i += 1;
		}
	}

	pub fn deinit(self: *Self, alloc: std.mem.Allocator) void {
		if (self.array) |*v| v.deinit(alloc);
		if (self.hashmap) |*v| v.deinit(alloc);
		self.objRefs.deinit(alloc);
	}
};

pub const MergeOpts = struct {
	const Self = @This();

	intFloatMerge: bool = true,
	optionalMerge: bool = true,

	pub fn typeInfoIsEql(self: Self, a: TypeInfo, b: TypeInfo) bool {
		if ((a.string == null) != (b.string == null)) return false;

		if ((a.number == null) != (b.number == null)) return false;
		// int/float merging is not allowed & number is set
		if (!self.intFloatMerge and a.number != null) {
			if ((a.number.?.maxInt != null) != (b.number.?.maxInt != null)) return false;
			if ((a.number.?.floatMinBitWidth != null) != (b.number.?.floatMinBitWidth != null)) return false;
		}

		if ((a.bool == null) != (b.bool == null)) return false;

		// only check optionals if merging is not allowed
		if (!self.optionalMerge) if ((a.optional == null) != (b.optional == null)) return false;

		// arrays
		if ((a.array == null) != (b.array == null)) return false;
		if (a.array) |aArr| if (!self.typeInfoIsEql(aArr.types.*, b.array.?.types.*)) return false;

		// objRefs
		if (a.objRefs.items.len != b.objRefs.items.len) return false;
		for (a.objRefs.items) |v| if (std.mem.indexOfScalar(*Object, b.objRefs.items, v) == null) return false;
		
		return true;
	}

	pub fn objectsAreEql(self: Self, a: *Object, b: *Object) bool {
		if (a == b) return true;

		// check a has all of b's fields and that they are equal
		var bIter = b.fields.iterator();
		while (bIter.next()) |v| {
			const objField = a.fields.get(v.key_ptr.*) orelse return false;
			if (!self.typeInfoIsEql(v.value_ptr.*, objField)) return false;
		}

		// check b has all of a's fields
		var aIter = a.fields.iterator();
		while (aIter.next()) |v| if (!b.fields.contains(v.key_ptr.*)) return false;

		return true;
	}
};

pub const TypeSet = struct {
	const Self = @This();

	opts: MergeOpts,

	nameBacker: std.ArrayList([]const u8) = .{},
	// TODO should container be its own thing? I think so
	objects: std.ArrayList(*Object) = .{},

	pub fn merge(alloc: std.mem.Allocator, a: *Self, b: *Self, mo: MergeOpts) !void {
		// namebacker
		var i: usize = 0;
		while (i < b.nameBacker.items.len) {
			const v = b.nameBacker.items[i];
			if (indexOfString(a.nameBacker.items, v) == null) {
				try a.nameBacker.append(alloc, v);
				_ = b.nameBacker.swapRemove(i);
			}
			else i += 1;
		}

		// objects
		i = 0;
		while (i < b.objects.items.len) {
			const v = b.objects.items[i];
			if (std.mem.indexOfScalar(*Object, a.objects.items, v) == null) {
				// TODO update string references (if the name already existed in a, then the b ref will end up getting deleted)
				try a.objects.append(alloc, v);
				_ = b.objects.swapRemove(i);
			}
			else i += 1;
		}

		b.deinit(alloc);
		try a.mergeAll(alloc, mo);
	}

	pub fn newObject(self: *Self, alloc: std.mem.Allocator, name: ?[]const u8) !*Object {
		const out = try alloc.create(Object);
		errdefer alloc.destroy(out);

		try self.objects.append(alloc, out);
		errdefer _ = self.objects.pop();
		out.* = .{};

		if (name) |v| try out.appendName(alloc, self, try self.getBackedName(alloc, v));

		return out;
	}

	pub fn mergeIntoFirstMatch(self: *Self, alloc: std.mem.Allocator, filter: *const fn (obj: *Object) bool) !void {
		const first: *Object = blk: {
			for (self.objects.items) |v| if (filter(v)) break :blk v;
			return;
		};

		var i: usize = 0;
		while (i < self.objects.items.len) {
			const v = self.objects.items[i];

			if (v == first or !filter(v)) {
				i += 1;
				continue;
			}

			// merge and replace
			try first.merge(alloc, self, v);
			self.replaceObject(v, first);
			self.removeObject(alloc, v);
		}
	}

	pub fn objectIsReferenced(self: *Self, obj: *Object) bool {
		for (self.objects.items) |v| if (v != obj and v.referencesObject(obj)) return true;
		return false;
	}

	// TODO this will never work if container is not protected?
	pub fn removeUnreferencedObjects(self: *Self, alloc: std.mem.Allocator) void {
		blk: while (true) {
			for (self.objects.items) |v| {
				if (self.objectIsReferenced(v)) continue;

				self.removeObject(alloc, v);
				v.deinit(alloc);
				continue :blk;
			}

			break;
		}
	}

	pub fn removeObjectsNotReferencedBy(self: *Self, alloc: std.mem.Allocator, obj: *Object) void {
		var i: usize = 0;
		while (i < self.objects.items.len) {
			const v = self.objects.items[i];
			if (v == obj) {
				i += 1;
				continue;
			}

			if (!obj.referencesObject(v)) {
				self.removeObject(alloc, v);
				v.deinit(alloc);
			}
			else i += 1;
		}
	}

	pub fn mergeAll(self: *Self, alloc: std.mem.Allocator, mo: MergeOpts) !void {
		var i: usize = 0;
		while (i < self.objects.items.len) {
			defer i += 1;
			const a = self.objects.items[i];

			var j: usize = i + 1;
			while (j < self.objects.items.len) {
				const b = self.objects.items[j];

				if (mo.objectsAreEql(a, b)) {
					try a.merge(alloc, self, b);
					self.replaceObject(b, a);
					self.removeObject(alloc, b);
					b.deinit(alloc);
				}
				else j += 1;
			}
		}
	}

	pub fn removeObject(self: *Self, alloc: std.mem.Allocator, obj: *Object) void {
		// remove obj
		_ = self.objects.orderedRemove(std.mem.indexOfScalar(*Object, self.objects.items, obj).?);

		// remove all references to obj
		var i: usize = 0;
		while (i < self.objects.items.len) {
			self.objects.items[i].removeObjRef(alloc, obj);

			// check if obj is empty
			if (self.objects.items[i].isEmpty()) {
				// replace object ref with empty
				// deinit object
				// remove object
				self.replaceObject(self.objects.items[i], &Object.empty);
				self.objects.items[i].deinit(alloc);
				_ = self.objects.orderedRemove(i);
			}
			else i += 1;
		}
	}

	pub fn replaceObject(self: *Self, old: *Object, new: *Object) void {
		for (self.objects.items) |obj| {
			var iter = obj.fields.iterator();
			while (iter.next()) |field| field.value_ptr.replaceObjRef(self.*, old, new);
		}
	}

	pub fn printRefName(self: Self, obj: *Object) void {
		const name = obj.names.items[0];

		// TODO reserved names
		// TODO names with ' ' '-' '/'
		// title case
		if (name[0] >= 97 and name[0] <= 122) {
			std.debug.print("{c}", .{name[0] - 32});
			if (name.len > 1) std.debug.print("{s}", .{name[1..]});
		}
		else std.debug.print("{s}", .{name});

		var count: usize = 0;
		for (self.objects.items) |v| {
			if (obj == v) break;
			if (indexOfString(v.names.items, name) != null) count += 1;
		}

		if (count > 0) std.debug.print("{d}", .{count});
	}

	pub fn getBackedName(self: *Self, alloc: std.mem.Allocator, name: []const u8) ![]const u8 {
		if (indexOfString(self.nameBacker.items, name)) |v| return self.nameBacker.items[v];
		try self.nameBacker.append(alloc, try alloc.dupe(u8, name));
		return self.nameBacker.items[self.nameBacker.items.len - 1];
	}

	pub fn hasObject(self: *Self, obj: *Object) bool {
		for (self.objects.items) |v| if (v == obj) return true;
		return false;
	}

	pub fn hasEqualObject(self: *Self, obj: *Object) ?*Object {
		for (self.objects.items, 0..) |v, i| if (self.opts.objectsAreEql(v, obj)) return self.objects.items[i];
		return null;
	}

	pub fn print(self: Self) void {
		for (self.objects.items) |v| v.print(self);
	}

	pub fn deinit(self: *Self, alloc: std.mem.Allocator) void {
		for (self.objects.items) |v| v.deinit(alloc);
		self.objects.deinit(alloc);

		// names are deinited last for debugging
		for (self.nameBacker.items) |v| alloc.free(v);
		self.nameBacker.deinit(alloc);
	}
};

pub const Types = enum {
	const Self = @This();

	object,
	array,
	string,
	number,
	bool,
	optional,

	const DetermineErr = std.Io.Reader.Error || error {UnexpectedFirstCharDeterminingType};

	pub fn determine(reader: *std.Io.Reader) Self.DetermineErr!Self {
		return switch (try reader.peekByte()) {
			Object.parseFirstChar => .object,
			Array.parseFirstChar  => .array,
			String.parseFirstChar => .string,
			'0'...'9', '+', '-' => .number,
			't', 'f' => .bool,
			Optional.parseFirstChar => .optional,
			else => return error.UnexpectedFirstCharDeterminingType,
		};
	}
};

fn parseIntoTypeInfo(alloc: std.mem.Allocator, reader: *std.Io.Reader, typeSet: *TypeSet, typeInfo: *TypeInfo, name: ?[]const u8) !void {
	switch (try Types.determine(reader)) {
		.string => {
			const len = try String.parse(reader);
			if (typeInfo.string == null) typeInfo.string = .{};
			typeInfo.string.?.append(len);
		},
		.number => {
			const num = try Number.parse(reader);
			if (typeInfo.number == null) typeInfo.number = .{};
			switch (num) {
				.int => typeInfo.number.?.appendInt(num.int),
				.float => typeInfo.number.?.appendFloat(num.float),
			}
		},
		.bool => {
			const res = try Bool.parse(reader);
			if (typeInfo.bool == null) typeInfo.bool = .{};
			typeInfo.bool.?.append(res);
		},
		.optional => {
			try Optional.parse(reader);
			if (typeInfo.optional == null) typeInfo.optional = .{};
			typeInfo.optional.?.hasNull = true;
		},
		.object => try typeInfo.appendObjRef(alloc, try Object.parse(alloc, reader, typeSet, name)),
		.array  => {
			var array = Array.parse(alloc, reader, typeSet, name) catch |err| switch (err) {
				error.UnknownArrayType => return,
				else => return err,
			};
			if (typeInfo.array == null) typeInfo.array = array
			else {
				try typeInfo.array.?.types.merge(alloc, array.types.*);
				array.deinit(alloc);
			}
		},
	}
}

pub fn generate(alloc: std.mem.Allocator, reader: *std.Io.Reader, opts: MergeOpts) !TypeSet {
	// increase buffer to at least min
	var buf: [128]u8 = undefined;
	if (reader.buffer.len < 128) {
		std.mem.copyForwards(u8, buf[reader.seek..reader.end], reader.buffer[reader.seek..reader.end]);
		reader.buffer = &buf;
	}

	var typeSet = TypeSet {.opts = opts};
	const containerBackedName = try typeSet.getBackedName(alloc, "Container");

	try discard(reader, whitespace);
	switch (try Types.determine(reader)) {
		.object => _ = try Object.parse(alloc, reader, &typeSet, containerBackedName),
		// TODO container type
		.array => _ = try Array.parse(alloc, reader, &typeSet, containerBackedName),
		else => return error.InvalidContainerType,
	}

	return typeSet;
}

pub fn generateInto(alloc: std.mem.Allocator, reader: *std.Io.Reader, ts: *TypeSet) !void {
	// increase buffer to at least min
	var buf: [128]u8 = undefined;
	if (reader.buffer.len < 128) {
		std.mem.copyForwards(u8, buf[reader.seek..reader.end], reader.buffer[reader.seek..reader.end]);
		reader.buffer = &buf;
	}

	const containerBackedName = try ts.getBackedName(alloc, "Container");

	try discard(reader, whitespace);
	switch (try Types.determine(reader)) {
		.object => _ = try Object.parse(alloc, reader, ts, containerBackedName),
		// TODO container type
		.array => _ = try Array.parse(alloc, reader, ts, containerBackedName),
		else => return error.InvalidContainerType,
	}
}
