const std = @import("std");
const core = @import("core");

test "parseSize parses K/M/G suffixes" {
	try std.testing.expectEqual(@as(u64, 1024), try core.parseSize("1K"));
	try std.testing.expectEqual(@as(u64, 10 * 1024 * 1024), try core.parseSize("10M"));
	try std.testing.expectEqual(@as(u64, 2 * 1024 * 1024 * 1024), try core.parseSize("2G"));
}

test "parseSize rejects invalid values" {
	try std.testing.expectError(core.ParseSizeError.Invalid, core.parseSize(""));
	try std.testing.expectError(core.ParseSizeError.Invalid, core.parseSize("abc"));
	try std.testing.expectError(core.ParseSizeError.Invalid, core.parseSize("-3"));
}

test "parseSeed parses decimal and hex inputs" {
	try std.testing.expectEqual(@as(u64, 42), try core.parseSeed("42"));
	try std.testing.expectEqual(@as(u64, 42), try core.parseSeed("0x2a"));
	try std.testing.expectEqual(@as(u64, 3735928559), try core.parseSeed("deadBEEF"));
	try std.testing.expectEqual(@as(u64, 17), try core.parseSeed(" \t17\n"));
}

test "parseSeed rejects invalid inputs" {
	try std.testing.expectError(core.ParseSeedError.Invalid, core.parseSeed(""));
	try std.testing.expectError(core.ParseSeedError.Invalid, core.parseSeed(" "));
	try std.testing.expectError(core.ParseSeedError.Invalid, core.parseSeed("0x"));
	try std.testing.expectError(core.ParseSeedError.Invalid, core.parseSeed("0xgg"));
	try std.testing.expectError(core.ParseSeedError.Invalid, core.parseSeed("12xz"));
}

test "u64ToHexLower matches Lua formatting" {
	var buf: [18]u8 = undefined;

	try std.testing.expectEqualStrings("0x0", core.u64ToHexLower(0, &buf));
	try std.testing.expectEqualStrings("0x2a", core.u64ToHexLower(42, &buf));
	try std.testing.expectEqualStrings("0xdeadbeef", core.u64ToHexLower(0xDEADBEEF, &buf));
	try std.testing.expectEqualStrings("0xffffffffffffffff", core.u64ToHexLower(std.math.maxInt(u64), &buf));
}

test "trimAsciiWhitespace trims leading and trailing ASCII whitespace" {
	try std.testing.expectEqualStrings("abc", core.trimAsciiWhitespace(" \tabc\n"));
	try std.testing.expectEqualStrings("abc", core.trimAsciiWhitespace("abc"));
	try std.testing.expectEqualStrings("", core.trimAsciiWhitespace(" \r\n\t "));
}

test "digit classifier helpers classify sets, not single examples" {
	try std.testing.expect(core.isDecimalDigits("0123456789"));
	try std.testing.expect(!core.isDecimalDigits("12a3"));
	try std.testing.expect(!core.isDecimalDigits(""));

	try std.testing.expect(core.isHexDigits("09aAfF"));
	try std.testing.expect(!core.isHexDigits("0x2a"));
	try std.testing.expect(!core.isHexDigits("12xz"));
	try std.testing.expect(!core.isHexDigits(""));
}
