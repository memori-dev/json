const std = @import("std");

pub const ParseIntErr = std.Io.Reader.Error || std.fmt.ParseIntError || error {
	SignInUnsignedType,
	SignPastZeroIndex,
	DecimalInInt,
	ExponentInInt,
	InvalidCharacter,
	Empty
};

// TODO pass in possible terminating chars eg (',', ']', '\n', ' ', '\r', '\t') for arrays, to get entire int in one read
pub fn parseInt(comptime T: type, reader: *std.Io.Reader) ParseIntErr!T {
	const ti = @typeInfo(T).int;

	// 78 handles up to 256 bits
	// TODO buf size based on ti.bits
	var buf: [78]u8 = undefined;
	var bufIndex: u8 = 0;

	while (true) switch (try reader.peekByte()) {
		// sign
		'-' => {
			if (ti.signedness == .unsigned) return error.SignInUnsignedType;
			if (bufIndex != 0) return error.SignPastZeroIndex;
			buf[bufIndex] = reader.takeByte() catch unreachable;
			bufIndex += 1;
		},
		'+' => {
			if (bufIndex != 0) return error.SignPastZeroIndex;
			reader.toss(1);
		},

		// integers
		'0'...'9' => {
			buf[bufIndex] = reader.takeByte() catch unreachable;
			bufIndex += 1;
		},
		
		// field/object/array end
		',', '}', ']' => break,
		
		// whitespace
		' ', '\t', '\r', '\n' => break,

		else => return error.InvalidCharacter,
	};

	if (bufIndex == 0) return error.Empty;
	return std.fmt.parseInt(T, buf[0..bufIndex], 10);
}

pub const ParseFloatErr = std.Io.Reader.Error || std.fmt.ParseFloatError || error {
	NegativeSignInInvalidLocation,
	PositiveSignInInvalidLocation,
	SecondDecimal,
	DecimalAfterExp,
	SecondExp,
	InvalidCharacter,
	Empty,
};

// TODO pass in possible terminating chars eg (',', ']', '\n', ' ', '\r', '\t') for arrays, to get entire float in one read
pub fn parseFloat(comptime T: type, reader: *std.Io.Reader) ParseFloatErr!T {
	// TODO what is a reasonable max length for floats?
	var buf: [64]u8 = undefined;
	var bufIndex: u8 = 0;
	var decimalFound = false;
	var expFound = false;

	while (true) switch (try reader.peekByte()) {
		'-' => {
			// valid if first byte or proceeding exponent's e/E
			if (bufIndex == 0 or buf[bufIndex-1] == 'e' or buf[bufIndex-1] == 'E') {
				buf[bufIndex] = reader.takeByte() catch unreachable;
				bufIndex += 1;
				continue;
			}
			
			return error.NegativeSignInInvalidLocation;
		},

		'+' => {
			// ignore while first byte
			if (bufIndex == 0) {
				reader.toss(1);
				continue;
			}
			
			// valid if proceeding exponent's e/E
			if (buf[bufIndex-1] == 'e' or buf[bufIndex-1] == 'E') {
				buf[bufIndex] = reader.takeByte() catch unreachable;
				bufIndex += 1;
				continue;
			}

			return error.PositiveSignInInvalidLocation;
		},

		'.' => {
			if (decimalFound) return error.SecondDecimal;
			if (expFound) return error.DecimalAfterExp;
			decimalFound = true;
			buf[bufIndex] = reader.takeByte() catch unreachable;
			bufIndex += 1;
		},

		'e', 'E' => {
			if (expFound) return error.SecondExp;
			expFound = true;
			buf[bufIndex] = reader.takeByte() catch unreachable;
			bufIndex += 1;
		},

		'0'...'9' => {
			buf[bufIndex] = reader.takeByte() catch unreachable;
			bufIndex += 1;
		},
		
		// field/object/array end
		',', '}', ']' => break,
		
		// whitespace
		' ', '\t', '\r', '\n' => break,

		else => return error.InvalidCharacter,
	};

	if (bufIndex == 0) return error.Empty;
	return std.fmt.parseFloat(T, buf[0..bufIndex]);
}
