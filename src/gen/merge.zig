const std = @import("std");
const util = @import("../util.zig");

fn printDepth(depth: usize) void {
	for (0..depth) |_| std.debug.print("   ", .{});
}

pub fn RCType(comptime T: type) type {
	return struct {
		const Self = @This();
	
		ptr: T,
		count: usize = 1,

		pub fn incr(self: *Self) void {self.count += 1;}
		pub fn decr(self: *Self) usize {self.count -= 1; return self.count;}
	};
}

pub const Backer = struct {
	const Self = @This();

	alloc: std.mem.Allocator,

	names: std.ArrayList(RCType([]const u8)) = .{},
	types: std.ArrayList(*Type) = .{},

	pub fn getName(self: *Self, name: []const u8) ![]const u8 {
		// find name & incr
		for (self.names.items) |*v| if (std.mem.eql(u8, v.ptr, name)) {
			v.incr();
			return v.ptr;
		};

		// insert new name
		const out = try self.alloc.dupe(name);
		try self.names.append(self.alloc, .{.ptr = out});
	}

	pub fn deinitName(self: *Self, name: []const u8) void {
		for (self.names.items, 0..) |*v, i| if (v.ptr.ptr == name.ptr) {
			if (v.decr() == 0) {
				self.alloc.free(v.ptr);
				_ = self.names.swapRemove(i);
			}

			return;
		};

		unreachable;
	}

	pub fn newType(self: *Self) std.mem.Allocator.Error!*Type {
		const out = try self.alloc.create(Type);
		out.* = .{};
		errdefer self.alloc.destroy(out);
		try self.types.append(self.alloc, out);
		return out;
	}

	pub fn deinitType(self: *Self, t: *Type) void {
		for (self.types.items, 0..) |v, i| if (t == v) {
			t.deinit(self.alloc);
			self.alloc.destroy(t);
			_ = self.types.orderedRemove(i);

			return;
		};

		unreachable;
	}
};

pub const Field = struct {
	const Self = @This();

	name: []const u8,
	type: *Type,

	pub fn deinit(self: *Self, backer: *Backer) void {
		backer.deinitType(self.type);
		backer.deinitName(self.name);
	}

	pub fn eql(a: Self, b: Self) bool {
		return std.mem.eql(u8, a.name, b.name)
			and a.type.eql(b.type);
	}

	// TODO free toMerge.name?
	pub fn merge(self: *Self, backer: *Backer, toMerge: Self) !void {
		return self.type.merge(backer, toMerge);
	}
};

pub const Type = struct {
	const Self = @This();

	string:   ?String = null,
	number:   ?Number = null,
	bool:     ?Bool   = null,
	optional:  bool   = false,
	array:    ?Array  = null,
	// TODO hashmap
	objects:  std.ArrayList(Object) = .{},

	pub fn deinit(self: *Self, backer: *Backer) void {
		for (self.objects.items) |*v| v.deinit(backer);
		self.objects.deinit(backer.alloc);

		if (self.array) |*v| v.deinit(backer);
		if (self.string) |*v| v.deinit(backer);
	}

	// TODO
	pub fn eql(a: Self, b: Self) bool {
		if (a.objects.items.len != b.objects.items.len) return false;

		return true;
	}

	// TODO
	pub fn getEqlObject(self: Self, obj: Object) ?*Object {
		for (self.objects.items) |*v| if (v.*.eql(obj)) return v;
		return null;
	}

	// TODO
	pub fn merge(self: *Self, backer: *Backer, toMerge: *Self) !void {
		for (toMerge.objects.items) |v| {

		}
	}

	pub fn parseInto(self: *Self, backer: *Backer, reader: *std.Io.Reader) !void {
		switch (try Types.determine(reader)) {
			.object => {
				const obj = try Object.parse(backer, reader);
				errdefer obj.deinit(backer);

				if (self.getEqlObject(obj)) |srcObj| {
					srcObj.merge(obj);
					obj.deinit(alloc);
				}
				else try self.objects.append(backer.alloc, obj);
			},

			// TODO merge
			.array => {
				const arr = try Array.parse(backer, reader);
				errdefer arr.deinit(alloc);
			},

			// TODO merge
			//.string => String.parse(reader),
			//const n = try Self.parse(reader);
			//if (type.string == null) type.string = .{};
			//try type.string.?.lens.append(alloc, n);

			// TODO merge
			//.number => Number.parse(reader),

			// TODO merge
			//.bool => Bool.parse(reader),
			
			// TODO merge
			//.optional => Optional.parse(reader),
			
			else => unreachable,
		}
	}

	pub fn debugPrint(self: Self, depth: usize) void {
		switch (self) {
			.object => |v| {
				printDepth(depth);
				std.debug.print("object {{\n", .{});

				for (v.fields.items) |f| {
					printDepth(depth + 1);
					std.debug.print("{s}: ", .{f.name});
					debugPrint(f.type, depth + 1);
					std.debug.print(",\n", .{});
				}

				printDepth(depth);
				std.debug.print("}}", .{});
			},
			.array => |v| {
				printDepth(depth);
				std.debug.print("array[{d}] {{", .{v.types.items.len});

				for (v.types.items) |t| {
					printDepth(depth + 1);
					debugPrint(t, depth + 1);
					std.debug.print(",\n", .{});
				}

				printDepth(depth);
				std.debug.print("}}", .{});
			},
			.string, .number, .bool, .optional => std.debug.print("{s}", .{@tagName(self)}),
		}
	}
};

const ParseRes = union(Types) {
	object:   Object,
	array:    Array,
	string:   String,
	number:   Number,
	bool:     Bool,
	optional: void,
};

pub fn parse(backer: *Backer, reader: *std.Io.Reader) !ParseRes {
	// increase buffer to at least min
	var buf: [128]u8 = undefined;
	if (reader.buffer.len < 128) {
		std.mem.copyForwards(u8, buf[reader.seek..reader.end], reader.buffer[reader.seek..reader.end]);
		reader.buffer = &buf;
	}

	try util.discard(reader, util.whitespace);
	return switch (try Types.determine(reader)) {
		.object   => .{.object   = try Object.parse(backer, reader)},
		.array    => .{.array    = try Array.parse(backer, reader)},
		.string   => .{.string   = try String.fromParseRes(backer.alloc, try String.parse(backer.alloc, reader))},
		.number   => .{.number   = Number.fromParseRes(try Number.parse(reader))},
		.bool     => .{.bool     = Bool.fromParseRes(try Bool.parse(reader))},
		.optional => .{.optional = try Optional.parse(reader)},
	};
}

// dont remember where these were pulled from
pub const MergeFnErr = std.mem.Allocator.Error || error {IncompatibleKeyTypes};

pub const MergeFn = fn (alloc: std.mem.Allocator, ts: *json.TypeSet, out: *json.Object, ti: *json.TypeInfo, obj: *json.Object) MergeFnErr!void;

pub const Merger = struct {
	const Self = @This();

	objectsCopy: std.ArrayList(*json.Object),

	pub fn init(alloc: std.mem.Allocator, ts: json.TypeSet) !Self {
		return .{.objectsCopy = try std.ArrayList(*json.Object).initCapacity(alloc, ts.objects.items.len)};
	}

	pub fn start(self: *Self, ts: json.TypeSet) *Self {
		self.objectsCopy.clearRetainingCapacity();
		self.objectsCopy.appendSliceAssumeCapacity(ts.objects.items);
		return self;
	}

	pub fn filter(self: *Self, comptime predicate: fn (*json.Object) bool) *Self {
		var i: usize = 0;
		while (i < self.objectsCopy.items.len) {
			if (predicate(self.objectsCopy.items[i])) i += 1
			else _ = self.objectsCopy.swapRemove(i);
		}

		return self;
	}

	pub fn filterName(self: *Self, name: []const u8) *Self {
		var i: usize = 0;
		while (i < self.objectsCopy.items.len) {
			if (json.indexOfString(self.objectsCopy.items[i].names.items, name) != null) i += 1
			else _ = self.objectsCopy.swapRemove(i);
		}

		return self;
	}

	pub fn filterNames(self: *Self, names: []const []const u8) *Self {
		var i: usize = 0;
		blk: while (i < self.objectsCopy.items.len) {
			for (names) |name| if (json.indexOfString(self.objectsCopy.items[i].names.items, name) != null) {
				i += 1;
				continue :blk;
			};
			
			_ = self.objectsCopy.swapRemove(i);
		}

		return self;
	}

	pub fn filterFieldKey(self: *Self, name: []const u8) *Self {
		var i: usize = 0;
		while (i < self.objectsCopy.items.len) {
			if (self.objectsCopy.items[i].fields.contains(name)) i += 1
			else _ = self.objectsCopy.swapRemove(i);
		}

		return self;
	}

	pub fn filterFieldKeys(self: *Self, names: []const []const u8) *Self {
		var i: usize = 0;
		blk: while (i < self.objectsCopy.items.len) {
			for (names) |name| if (!self.objectsCopy.items[i].fields.contains(name)) {
				_ = self.objectsCopy.swapRemove(i);
				continue :blk;
			};

			i += 1;
		}

		return self;
	}

	pub fn debug(self: *Self, ts: json.TypeSet) *Self {
		std.debug.print("debug merger\n", .{});
		for (self.objectsCopy.items) |v| v.print(ts);
		return self;
	}

	pub fn mergeIntoFirst(self: *Self, alloc: std.mem.Allocator, ts: *json.TypeSet) !?*json.Object {
		if (self.objectsCopy.items.len == 0) return null;
		const first = self.objectsCopy.items[0];

		for (self.objectsCopy.items) |v| {
			if (v == first) continue;

			// merge and replace
			try objectMerge(alloc, ts, first, v);
			ts.replaceObject(v, first);
			ts.removeObject(alloc, v);
			v.deinit(alloc);
		}

		try typeSetMergeAll(ts, alloc, .{});
		return first;
	}

	// TODO replace first instance with new hashmap object
	pub fn mergeIntoStringHashmap(self: *Self, alloc: std.mem.Allocator, ts: *json.TypeSet, key: []const u8, comptime merge: MergeFn) MergeFnErr!void {
		if (self.objectsCopy.items.len == 0) return;

		const out = try alloc.create(json.Object);
		out.* = .{};
		errdefer alloc.destroy(out);
		errdefer out.deinit(alloc);

		try ts.objects.append(alloc, out);
		errdefer _ = ts.objects.pop();

		try out.fields.put(alloc, try ts.getBackedName(alloc, key), .{
			.hashmap = try json.HashMap.init(alloc, .{.string = .{}}),
		});
		const typeInfo = out.fields.getPtr(key).?;

		for (self.objectsCopy.items) |v| {
			try merge(alloc, ts, out, typeInfo, v);
			ts.replaceObject(v, out);
			ts.removeObject(alloc, v);
			v.deinit(alloc);
		}

		try typeSetMergeAll(ts, alloc, .{});
	}
};
