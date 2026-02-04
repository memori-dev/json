const std = @import("std");

pub const ParseErr = std.Io.Reader.Error || error {
	UnexpectedFirstCharParsingBool,
	IncorrectCharParsingBool
};

// TODO 0 & 1
// TODO strings: "true" & "false"
pub fn parse(reader: *std.Io.Reader) ParseErr!bool {
	switch (try reader.takeByte()) {
		't'  => if (std.mem.eql(u8, "rue", try reader.take(3))) return true,
		'f'  => if (std.mem.eql(u8, "alse", try reader.take(4))) return false,
		else => return error.UnexpectedFirstCharParsingBool,
	}

	return error.IncorrectCharParsingBool;
}
