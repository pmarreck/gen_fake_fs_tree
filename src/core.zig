const std = @import("std");

pub const ParseSizeError = error{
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
