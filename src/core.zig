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
