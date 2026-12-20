const std = @import("std");

pub const ParseSizeError = error{
	Invalid,
	Overflow,
};

pub const ParseSeedError = error{
	Invalid,
	Overflow,
};

fn trimWhitespace(input: []const u8) []const u8 {
	var start: usize = 0;
	var end: usize = input.len;

	while (start < end and std.ascii.isWhitespace(input[start])) : (start += 1) {}
	while (end > start and std.ascii.isWhitespace(input[end - 1])) : (end -= 1) {}

	return input[start..end];
}

pub fn trimAsciiWhitespace(input: []const u8) []const u8 {
	return trimWhitespace(input);
}

pub fn parseSize(input: []const u8) ParseSizeError!u64 {
	const trimmed = trimWhitespace(input);
	if (trimmed.len == 0) {
		return ParseSizeError.Invalid;
	}

	var factor: f64 = 1;
	var number_part = trimmed;
	const last = trimmed[trimmed.len - 1];
	switch (last) {
		'k', 'K' => {
			factor = 1024;
			number_part = trimmed[0 .. trimmed.len - 1];
		},
		'm', 'M' => {
			factor = 1024 * 1024;
			number_part = trimmed[0 .. trimmed.len - 1];
		},
		'g', 'G' => {
			factor = 1024 * 1024 * 1024;
			number_part = trimmed[0 .. trimmed.len - 1];
		},
		else => {},
	}

	if (number_part.len == 0) {
		return ParseSizeError.Invalid;
	}

	const value = std.fmt.parseFloat(f64, number_part) catch {
		return ParseSizeError.Invalid;
	};
	if (value < 0) {
		return ParseSizeError.Invalid;
	}

	const scaled = @floor(value * factor);
	if (scaled > @as(f64, @floatFromInt(std.math.maxInt(u64)))) {
		return ParseSizeError.Overflow;
	}
	return @as(u64, @intFromFloat(scaled));
}

fn parseU64Mapped(input: []const u8, base: u8) ParseSeedError!u64 {
	return std.fmt.parseInt(u64, input, base) catch |err| switch (err) {
		error.InvalidCharacter => ParseSeedError.Invalid,
		error.Overflow => ParseSeedError.Overflow,
	};
}

fn isHexDigit(ch: u8) bool {
	return (ch >= '0' and ch <= '9') or (ch >= 'a' and ch <= 'f') or (ch >= 'A' and ch <= 'F');
}

fn isDecimalDigit(ch: u8) bool {
	return ch >= '0' and ch <= '9';
}

fn allHexDigits(input: []const u8) bool {
	if (input.len == 0) {
		return false;
	}
	for (input) |ch| {
		if (!isHexDigit(ch)) {
			return false;
		}
	}
	return true;
}

fn allDecimalDigits(input: []const u8) bool {
	if (input.len == 0) {
		return false;
	}
	for (input) |ch| {
		if (!isDecimalDigit(ch)) {
			return false;
		}
	}
	return true;
}

pub fn isHexDigits(input: []const u8) bool {
	return allHexDigits(input);
}

pub fn isDecimalDigits(input: []const u8) bool {
	return allDecimalDigits(input);
}

fn hasHexLetter(input: []const u8) bool {
	for (input) |ch| {
		if ((ch >= 'a' and ch <= 'f') or (ch >= 'A' and ch <= 'F')) {
			return true;
		}
	}
	return false;
}

pub fn parseSeed(input: []const u8) ParseSeedError!u64 {
	const trimmed = trimWhitespace(input);
	if (trimmed.len == 0) {
		return ParseSeedError.Invalid;
	}

	if (std.mem.startsWith(u8, trimmed, "0x") or std.mem.startsWith(u8, trimmed, "0X")) {
		const hex_part = trimmed[2..];
		if (hex_part.len == 0) {
			return ParseSeedError.Invalid;
		}
		return parseU64Mapped(hex_part, 16);
	}

	if (allHexDigits(trimmed) and hasHexLetter(trimmed)) {
		return parseU64Mapped(trimmed, 16);
	}

	if (!allDecimalDigits(trimmed)) {
		return ParseSeedError.Invalid;
	}

	return parseU64Mapped(trimmed, 10);
}

pub fn u64ToHexLower(value: u64, buffer: *[18]u8) []const u8 {
	return std.fmt.bufPrint(buffer, "0x{x}", .{value}) catch unreachable;
}

pub const Pcg32 = struct {
	const default_inc: u64 = 1442695040888963407;
	const multiplier: u64 = 6364136223846793005;

	state: u64,
	inc: u64,

	pub fn init(seed: u64) Pcg32 {
		var self = Pcg32{
			.state = 0,
			.inc = default_inc,
		};
		_ = self.nextU32();
		self.state +%= seed;
		_ = self.nextU32();
		return self;
	}

	pub fn nextU32(self: *Pcg32) u32 {
		const old = self.state;
		self.state = old *% multiplier +% self.inc;
		const xorshifted: u32 = @truncate(((old >> 18) ^ old) >> 27);
		const rot: u5 = @truncate(old >> 59);
		const left_rot: u5 = (0 -% rot) & 31;
		return (xorshifted >> rot) | (xorshifted << left_rot);
	}

	pub fn range(self: *Pcg32, start_value: u32, end_value: u32) u32 {
		const range_size: u64 = @as(u64, end_value) - @as(u64, start_value) + 1;
		if (range_size <= 1) {
			return start_value;
		}

		const full_u32_space: u64 = 4294967296;
		const bound: u64 = full_u32_space - (full_u32_space % range_size);

		while (true) {
			const r: u64 = self.nextU32();
			if (r < bound) {
				return start_value + @as(u32, @intCast(r % range_size));
			}
		}
	}

	pub fn uniform(self: *Pcg32) f64 {
		return @as(f64, @floatFromInt(self.nextU32())) / 4294967296.0;
	}
};

pub const NamePlanner = struct {
	const name_separators = [_][]const u8{ " ", "_", "-", "." };
	const dir_separators = [_][]const u8{ "_", "-" };
	const text_extensions = [_][]const u8{ ".txt", ".md", ".log", ".csv", ".json", ".xml", ".html", ".yaml", ".ini", ".cfg" };
	const binary_extensions = [_][]const u8{ ".bin", ".dat", ".db", ".raw" };
	const image_extensions = [_][]const u8{ ".png", ".jxl" };
	const source_extensions = [_][]const u8{ ".c", ".h", ".lua", ".sh", ".js", ".rb", ".go", ".rs" };
	const low_entropy_extensions = [_][]const u8{ ".bin", ".dat", ".log", ".bak" };

	const FileCategory = struct {
		name: []const u8,
		weight: u32,
		extensions: []const []const u8,
	};

	const file_categories = [_]FileCategory{
		.{ .name = "text", .weight = 30, .extensions = &text_extensions },
		.{ .name = "binary", .weight = 20, .extensions = &binary_extensions },
		.{ .name = "image", .weight = 15, .extensions = &image_extensions },
		.{ .name = "source", .weight = 25, .extensions = &source_extensions },
		.{ .name = "low_entropy", .weight = 10, .extensions = &low_entropy_extensions },
	};

	pub const FileSpec = struct {
		path: []u8,
		category: []const u8,
		extension: []const u8,
		target_size: u64,
	};

	allocator: std.mem.Allocator,
	rng: *Pcg32,
	words: []const []const u8,

	pub fn init(allocator: std.mem.Allocator, rng: *Pcg32, words: []const []const u8) NamePlanner {
		return .{
			.allocator = allocator,
			.rng = rng,
			.words = words,
		};
	}

	pub fn randomWord(self: *NamePlanner) []const u8 {
		if (self.words.len == 0) {
			return "";
		}
		const idx: usize = @intCast(self.rng.range(0, @intCast(self.words.len - 1)));
		return self.words[idx];
	}

	pub fn generateFilename(self: *NamePlanner) ![]u8 {
		var picked_words: std.ArrayListUnmanaged([]const u8) = .{};
		defer picked_words.deinit(self.allocator);

		const word_count: u32 = self.rng.range(1, 6);
		var w: u32 = 0;
		while (w < word_count) : (w += 1) {
			try picked_words.append(self.allocator, self.randomWord());
		}

		var out: std.ArrayListUnmanaged(u8) = .{};
		defer out.deinit(self.allocator);

		if (picked_words.items.len > 0) {
			try out.appendSlice(self.allocator, picked_words.items[0]);
		}

		var i: usize = 1;
		while (i < picked_words.items.len) : (i += 1) {
			const sep_idx: usize = @intCast(self.rng.range(0, name_separators.len - 1));
			try out.appendSlice(self.allocator, name_separators[sep_idx]);
			try out.appendSlice(self.allocator, picked_words.items[i]);
		}
		return out.toOwnedSlice(self.allocator);
	}

	pub fn generateDirname(self: *NamePlanner) ![]u8 {
		var picked_words: std.ArrayListUnmanaged([]const u8) = .{};
		defer picked_words.deinit(self.allocator);

		const word_count: u32 = self.rng.range(1, 3);
		var w: u32 = 0;
		while (w < word_count) : (w += 1) {
			try picked_words.append(self.allocator, self.randomWord());
		}

		var out: std.ArrayListUnmanaged(u8) = .{};
		defer out.deinit(self.allocator);

		if (picked_words.items.len > 0) {
			const word = picked_words.items[0];
			for (word) |ch| {
				try out.append(self.allocator, std.ascii.toLower(ch));
			}
		}

		var i: usize = 1;
		while (i < picked_words.items.len) : (i += 1) {
			const sep_idx: usize = @intCast(self.rng.range(0, dir_separators.len - 1));
			try out.appendSlice(self.allocator, dir_separators[sep_idx]);
			const word = picked_words.items[i];
			for (word) |ch| {
				try out.append(self.allocator, std.ascii.toLower(ch));
			}
		}
		return out.toOwnedSlice(self.allocator);
	}

	fn pathDepth(path: []const u8) u32 {
		if (path.len == 0) {
			return 0;
		}
		var slash_count: u32 = 0;
		for (path) |ch| {
			if (ch == '/') slash_count += 1;
		}
		return slash_count + 1;
	}

	pub fn planDirectoryStructure(self: *NamePlanner, max_depth: u32) ![][]u8 {
		var dirs: std.ArrayListUnmanaged([]u8) = .{};
		errdefer {
			for (dirs.items) |path| {
				self.allocator.free(path);
			}
			dirs.deinit(self.allocator);
		}

		try dirs.append(self.allocator, try self.allocator.dupe(u8, ""));

		const upper: u32 = @max(3, max_depth * 3);
		const num_dirs: u32 = self.rng.range(2, upper);
		var i: u32 = 0;
		while (i < num_dirs) : (i += 1) {
			const parent_idx: usize = @intCast(self.rng.range(0, @intCast(dirs.items.len - 1)));
			const parent = dirs.items[parent_idx];
			const parent_depth = pathDepth(parent);

			if (parent_depth < max_depth) {
				const dirname = try self.generateDirname();
				errdefer self.allocator.free(dirname);

				var full_path: []u8 = undefined;
				if (parent.len == 0) {
					full_path = dirname;
				} else {
					full_path = try std.fmt.allocPrint(self.allocator, "{s}/{s}", .{ parent, dirname });
					self.allocator.free(dirname);
				}

				try dirs.append(self.allocator, full_path);
			}
		}

		return dirs.toOwnedSlice(self.allocator);
	}

	fn pickCategory(self: *NamePlanner) *const FileCategory {
		var total: u32 = 0;
		for (file_categories) |cat| {
			total += cat.weight;
		}

		const pick = self.rng.range(1, total);
		var cumulative: u32 = 0;
		for (&file_categories) |*cat| {
			cumulative += cat.weight;
			if (pick <= cumulative) {
				return cat;
			}
		}
		return &file_categories[0];
	}

	fn pickExtension(self: *NamePlanner, cat: *const FileCategory) []const u8 {
		const idx: usize = @intCast(self.rng.range(0, @intCast(cat.extensions.len - 1)));
		return cat.extensions[idx];
	}

	pub fn normalRandomFloat(self: *NamePlanner, mean: f64, stddev: f64) f64 {
		var uniform_a = self.rng.uniform();
		const uniform_b = self.rng.uniform();
		if (uniform_a < 0.000001) {
			uniform_a = 0.000001;
		}
		const z0 = @sqrt(-2.0 * @log(uniform_a)) * @cos(2.0 * std.math.pi * uniform_b);
		return mean + z0 * stddev;
	}

	fn lognormalRandom(self: *NamePlanner, mu: f64, sigma: f64) f64 {
		return @exp(self.normalRandomFloat(mu, sigma));
	}

	pub fn planFiles(self: *NamePlanner, dirs: []const []const u8, max_files: u32, max_size: u64) ![]FileSpec {
		if (dirs.len == 0) {
			return error.NoDirectories;
		}

		var files: std.ArrayListUnmanaged(FileSpec) = .{};
		errdefer {
			for (files.items) |spec| {
				self.allocator.free(spec.path);
			}
			files.deinit(self.allocator);
		}

		var planned_size: u64 = 0;
		var i: u32 = 0;
		while (i < max_files) : (i += 1) {
			const dir_idx: usize = @intCast(self.rng.range(0, @intCast(dirs.len - 1)));
			const dir = dirs[dir_idx];

			const cat = self.pickCategory();
			const ext = self.pickExtension(cat);

			const basename = try self.generateFilename();
			defer self.allocator.free(basename);
			const filename = try std.fmt.allocPrint(self.allocator, "{s}{s}", .{ basename, ext });
			defer self.allocator.free(filename);

			const raw_size = self.lognormalRandom(8.0, 2.0);
			var target_size: u64 = @as(u64, @intFromFloat(@max(1.0, @floor(raw_size))));

			const remaining = max_size - planned_size;
			if (remaining <= 0) break;
			if (target_size > remaining) {
				target_size = remaining;
			}

			const path = if (dir.len == 0)
				try self.allocator.dupe(u8, filename)
			else
				try std.fmt.allocPrint(self.allocator, "{s}/{s}", .{ dir, filename });

			try files.append(self.allocator, .{
				.path = path,
				.category = cat.name,
				.extension = ext,
				.target_size = target_size,
			});

			planned_size += target_size;
			if (planned_size >= max_size) {
				break;
			}
		}

		return files.toOwnedSlice(self.allocator);
	}

	pub fn generateTextContent(self: *NamePlanner, size: usize) ![]u8 {
		var out: std.ArrayListUnmanaged(u8) = .{};
		defer out.deinit(self.allocator);

		var written: usize = 0;
		while (written < size) {
			const sentence_start = out.items.len;
			const sentence_len: u32 = self.rng.range(5, 15);

			var i: u32 = 0;
			while (i < sentence_len) : (i += 1) {
				if (i > 0) {
					try out.append(self.allocator, ' ');
				}
				const word = self.randomWord();
				if (i == 0 and word.len > 0) {
					try out.append(self.allocator, std.ascii.toUpper(word[0]));
					if (word.len > 1) {
						try out.appendSlice(self.allocator, word[1..]);
					}
				} else {
					try out.appendSlice(self.allocator, word);
				}
			}

			try out.appendSlice(self.allocator, ".\n");
			written += out.items.len - sentence_start;

			if (self.rng.range(1, 5) == 1) {
				try out.append(self.allocator, '\n');
				written += 1;
			}
		}

		if (out.items.len <= size) {
			return out.toOwnedSlice(self.allocator);
		}
		return self.allocator.dupe(u8, out.items[0..size]);
	}

	pub fn freeOwnedStrings(self: *NamePlanner, values: [][]u8) void {
		for (values) |value| {
			self.allocator.free(value);
		}
		self.allocator.free(values);
	}

	pub fn freeFileSpecs(self: *NamePlanner, specs: []FileSpec) void {
		for (specs) |spec| {
			self.allocator.free(spec.path);
		}
		self.allocator.free(specs);
	}
};
