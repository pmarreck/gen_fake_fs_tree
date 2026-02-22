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
