const std = @import("std");
const util = @import("../../util.zig");

// TODO parsing for non base 10 numbers
pub const Number = struct {
	const Self = @This();
	
	const floatMaxBitWidth = 128;
	const altFloatBitWidths = [_]type{f64, f32};
	//const altFloatBitWidths = [_]type{f32, f64};
	const floatMaxDiff = 0.000001;

	isSigned: bool  = false,
	maxInt:   ?u128 = null,
	//intMinBitWidth: ?u16 = null,
	floatMinBitWidth: ?u16 = null,

	pub fn appendInt(self: *Self, val: i128) void {
		const abs = @abs(val);
		if (abs != val) self.isSigned = true;
		self.maxInt = @max(self.maxInt orelse 0, abs);
	}

	pub fn appendFloat(self: *Self, val: f128) void {
		if (self.floatMinBitWidth == null) self.floatMinBitWidth = Self.floatMaxBitWidth;

		inline for (Self.altFloatBitWidths) |v| {
			const downCast: v = @floatCast(val);
			const upCast: f128 = @floatCast(downCast);

			// no loss of data
			if (@abs(val - upCast) < Self.floatMaxDiff) self.floatMinBitWidth = @min(self.floatMinBitWidth.?, @typeInfo(v).float.bits);
		}
	}

	pub fn merge(a: *Self, b: Self) void {
		a.isSigned = a.isSigned or b.isSigned;
		if (b.maxInt) |v| a.maxInt = @max(a.maxInt orelse 0, v);
		if (b.floatMinBitWidth) |v| a.floatMinBitWidth = @min(a.floatMinBitWidth orelse Self.floatMaxBitWidth, v);
		//self.intMinBitWidth = @max(self.intMinBitWidth, toMerge.intMinBitWidth);
		//self.floatMinBitWidth = @max(self.floatMinBitWidth, toMerge.floatMinBitWidth);
	}

	pub fn print(self: Self, _: TypeSet) void {		
		if (self.maxInt) |v| if (self.floatMinBitWidth == null) {
			var minBits = if (v == 0) 1 else std.math.log2(v) + 1;
			if (self.isSigned) minBits += 1;

			// min width of 8
			minBits = @max(8, minBits);
			// ceil to nearest power of 2
			const bitWidth = std.math.pow(u128, 2, std.math.log2_int_ceil(u128, minBits));

			const char: u8 = if (self.isSigned) 'i' else 'u';
			std.debug.print("{c}{d}", .{char, bitWidth});
			return;
		};
		
		if (self.floatMinBitWidth) |v| {
			std.debug.print("f{d}", .{v});
			return;
		}

		unreachable;
	}

	const ParseErr = PeekMaxErr || std.fmt.ParseIntError || std.fmt.ParseFloatError || error {FailedToFindNumberEnd, EmptyNumber};
	const ParseRes = union(enum) {
		int: i128,
		float: f128,
	};

	pub fn parse(reader: *std.Io.Reader) Self.ParseErr!Self.ParseRes {
		var buf = try peekMax(reader, 128);

		const endIndex = util.firstIndexOf(buf, util.whitespace ++ ",}") orelse return error.FailedToFindNumberEnd;
		if (endIndex == 0) return error.EmptyNumber;
		reader.toss(endIndex);
		buf = buf[0..endIndex];

		// check if float
		for (buf) |b| if (b == 'e' or b == 'E' or b == '.') 
			return .{.float = try std.fmt.parseFloat(f128, buf)};
		
		// is int
		return .{.int = try std.fmt.parseInt(i128, buf, 10)};
	}

	pub fn fromParseRes(pr: Self.ParseRes) Self {
		switch (pr) {
			.int => |val| {
				const abs = @abs(val);
				const isSigned = abs != val;

				var minBits = if (abs == 0) 1 else std.math.log2(abs) + 1;
				if (isSigned) minBits += 1;

				// min width of 8
				minBits = @max(8, minBits);
				// ceil to nearest power of 2
				const bitBitWidth = std.math.pow(u128, 2, std.math.log2_int_ceil(u128, minBits));

				return .{
					.isSigned = isSigned,
					.intMinBitWidth = bitBitWidth,
				};
			},
			.float => |val| {
				inline for (Self.altFloatBitWidths) |v| {
					const downCast: v = @floatCast(val);
					const upCast: f128 = @floatCast(downCast);

					if (@abs(val - upCast) < Self.floatAcceptablePrecisionLoss) return .{
						.floatMinBitWidth = @typeInfo(v).float.bits,
					};
				}

				return .{.floatMinBitWidth = 128};
			},
		}
	}
};
