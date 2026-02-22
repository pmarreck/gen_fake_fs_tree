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
