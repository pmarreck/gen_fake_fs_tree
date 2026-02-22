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

test "Pcg32 nextU32 matches Lua reference sequence" {
	var rng = core.Pcg32.init(0xDEADBEEF);
	const expected = [_]u32{
		3283094731,
		3888927911,
		550695258,
		2525947613,
		3520233979,
		402179199,
		2660933755,
		1358519106,
	};
	for (expected) |want| {
		try std.testing.expectEqual(want, rng.nextU32());
	}
}

test "Pcg32 range matches Lua reference sequence" {
	var rng = core.Pcg32.init(0xDEADBEEF);
	const expected = [_]u32{
		6, 16, 8, 13, 9, 14, 15, 11,
	};
	for (expected) |want| {
		try std.testing.expectEqual(want, rng.range(5, 19));
	}
}

test "Pcg32 uniform matches Lua reference values" {
	var rng = core.Pcg32.init(0xDEADBEEF);
	const expected = [_]f64{
		0.76440505939535797,
		0.90546158864162862,
		0.1282187313772738,
		0.58811800857074559,
		0.81961834314279258,
		0.093639641767367721,
	};
	for (expected) |want| {
		const got = rng.uniform();
		try std.testing.expectApproxEqAbs(want, got, 1e-15);
	}
}

test "NamePlanner generateFilename matches Lua reference sequence" {
	var rng = core.Pcg32.init(0xDEADBEEF);
	const words = [_][]const u8{ "Alpha", "Beta", "Gamma", "Delta" };
	var planner = core.NamePlanner.init(std.testing.allocator, &rng, &words);

	const expected = [_][]const u8{
		"Delta_Gamma",
		"Delta-Delta",
		"Gamma Alpha_Gamma.Delta Delta",
		"Beta",
		"Alpha.Delta",
	};

	for (expected) |want| {
		const got = try planner.generateFilename();
		defer std.testing.allocator.free(got);
		try std.testing.expectEqualStrings(want, got);
	}
}

test "NamePlanner generateDirname matches Lua reference sequence" {
	var rng = core.Pcg32.init(0xDEADBEEF);
	const words = [_][]const u8{ "Alpha", "Beta", "Gamma", "Delta" };
	var planner = core.NamePlanner.init(std.testing.allocator, &rng, &words);

	const expected = [_][]const u8{
		"delta-gamma",
		"delta_delta",
		"gamma_alpha",
		"delta",
		"beta_delta",
	};

	for (expected) |want| {
		const got = try planner.generateDirname();
		defer std.testing.allocator.free(got);
		try std.testing.expectEqualStrings(want, got);
	}
}

test "NamePlanner planDirectoryStructure matches Lua reference paths" {
	var rng = core.Pcg32.init(0xDEADBEEF);
	const words = [_][]const u8{ "Alpha", "Beta", "Gamma", "Delta" };
	var planner = core.NamePlanner.init(std.testing.allocator, &rng, &words);

	const dirs = try planner.planDirectoryStructure(3);
	defer planner.freeOwnedStrings(dirs);

	const expected = [_][]const u8{
		"",
		"gamma-beta-delta",
		"gamma_alpha",
		"alpha",
		"gamma-beta-delta/alpha",
		"gamma_alpha/beta-alpha-delta",
	};

	try std.testing.expectEqual(expected.len, dirs.len);
	for (expected, 0..) |want, idx| {
		try std.testing.expectEqualStrings(want, dirs[idx]);
	}
}

test "NamePlanner planFiles matches Lua reference specs" {
	var rng = core.Pcg32.init(0xDEADBEEF);
	const words = [_][]const u8{ "Alpha", "Beta", "Gamma", "Delta" };
	var planner = core.NamePlanner.init(std.testing.allocator, &rng, &words);
	const dirs = [_][]const u8{ "", "alpha", "gamma_alpha", "gamma-beta-delta/alpha" };

	const specs = try planner.planFiles(&dirs, 6, 50000);
	defer planner.freeFileSpecs(specs);

	const expected = [_]struct {
		path: []const u8,
		category: []const u8,
		extension: []const u8,
		target_size: u64,
	}{
		.{ .path = "gamma-beta-delta/alpha/Delta Delta-Delta.Gamma.Gamma Gamma.ini", .category = "text", .extension = ".ini", .target_size = 1594 },
		.{ .path = "Alpha.Delta.jxl", .category = "image", .extension = ".jxl", .target_size = 34748 },
		.{ .path = "Alpha Alpha_Delta.Alpha Alpha Delta.rs", .category = "source", .extension = ".rs", .target_size = 1137 },
		.{ .path = "Beta.Delta-Gamma Alpha.bin", .category = "binary", .extension = ".bin", .target_size = 37 },
		.{ .path = "gamma-beta-delta/alpha/Beta_Alpha-Delta-Beta.dat", .category = "low_entropy", .extension = ".dat", .target_size = 1997 },
		.{ .path = "Alpha Gamma-Gamma.log", .category = "low_entropy", .extension = ".log", .target_size = 564 },
	};

	try std.testing.expectEqual(expected.len, specs.len);
	for (expected, 0..) |want, idx| {
		try std.testing.expectEqualStrings(want.path, specs[idx].path);
		try std.testing.expectEqualStrings(want.category, specs[idx].category);
		try std.testing.expectEqualStrings(want.extension, specs[idx].extension);
		try std.testing.expectEqual(want.target_size, specs[idx].target_size);
	}
}

test "NamePlanner generateTextContent matches Lua reference fixture (seed DEADBEEF)" {
	var rng = core.Pcg32.init(0xDEADBEEF);
	const words = [_][]const u8{ "alpha", "beta", "gamma", "delta" };
	var planner = core.NamePlanner.init(std.testing.allocator, &rng, &words);

	const got = try planner.generateTextContent(96);
	defer std.testing.allocator.free(got);

	const expected =
		"Delta gamma beta delta delta delta gamma gamma gamma.\n" ++
		"Delta delta alpha beta delta alpha alpha b";
	try std.testing.expectEqual(@as(usize, 96), got.len);
	try std.testing.expectEqualStrings(expected, got);
}

test "NamePlanner generateTextContent matches Lua reference fixture (seed 42)" {
	var rng = core.Pcg32.init(0x2A);
	const words = [_][]const u8{ "alpha", "beta", "gamma", "delta" };
	var planner = core.NamePlanner.init(std.testing.allocator, &rng, &words);

	const got = try planner.generateTextContent(64);
	defer std.testing.allocator.free(got);

	const expected = "Beta delta delta beta gamma alpha delta alpha beta beta beta alp";
	try std.testing.expectEqual(@as(usize, 64), got.len);
	try std.testing.expectEqualStrings(expected, got);
}
