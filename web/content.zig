// Continue the planner's PCG stream in CLI creation order. The worker turns
// raw RGB into the requested lossless format before hashing each file.
const std = @import("std");
const core = @import("core");
const Planner = core.NamePlanner;
const Writer = std.Io.Writer;
const eq = std.mem.eql;

pub var width: u32 = 0;
pub var height: u32 = 0;

// @big_o {"function":"content.make","id":"generate","n":"target bytes","work":"output bytes","model":"O(n)"}
pub fn make(p: *Planner, file: Planner.FileSpec) ![]const u8 {
    const size: usize = @intCast(file.target_size);
    if (eq(u8, file.category, "text")) return p.generateTextContent(size);
    if (eq(u8, file.category, "image")) {
        const rgb = try pixels(p.rng, @intCast(size), p.allocator);
        // The CLI draws one extra number for its temporary PPM name.
        if (eq(u8, file.extension, ".jxl")) _ = p.rng.nextU32();
        return rgb;
    }
    // Source blocks consume complete RNG draws even if the file ends mid-block.
    const buffer = try p.allocator.alloc(u8, size + 4096);
    const data = buffer[0..size];
    if (eq(u8, file.category, "source")) {
        var w = Writer.fixed(buffer);
        try source(p, &w, size, file.extension);
    } else if (eq(u8, file.category, "binary")) {
        binary(p, data);
    } else if (eq(u8, file.category, "low_entropy")) {
        try repeated(p, data);
    } else return error.UnknownCategory;
    return data;
}

// @big_o {"function":"content.binary","id":"distributions","n":"bytes","work":"samples","model":"O(n)"}
fn binary(p: *Planner, data: []u8) void {
    var start: usize = 0;
    while (start < data.len) : (start += 4096) {
        const block = data[start..@min(start + 4096, data.len)];
        const kind = p.rng.range(1, 3);
        for (block) |*byte| {
            byte.* = switch (kind) {
                1 => @intCast(p.rng.range(0, 255)),
                2 => @intFromFloat(std.math.clamp(@floor(p.normalRandomFloat(128, 40) + 0.5), 0, 255)),
                else => @intFromFloat(@min(255, @floor(-@log(@max(0.000001, p.rng.uniform())) * 30))),
            };
        }
    }
}

fn phrase(p: *Planner, w: *Writer, n: u32) !void {
    for (0..n) |i| {
        if (i != 0) try w.writeByte(' ');
        try w.writeAll(p.randomWord());
    }
}

// @big_o {"function":"content.repeated","id":"patterns","n":"bytes","work":"bytes written","model":"O(n)"}
fn repeated(p: *Planner, data: []u8) !void {
    var rest = data;
    while (rest.len > 0) {
        const kind = p.rng.range(1, 4);
        if (kind <= 2) {
            const value: u8 = if (kind == 1) 0 else @intCast(p.rng.range(0, 255));
            const n = @min(rest.len, p.rng.range(64, if (kind == 1) 1024 else 512));
            @memset(rest[0..n], value);
            rest = rest[n..];
        } else {
            var buf: [256]u8 = undefined;
            var w = Writer.fixed(&buf);
            if (kind == 3) {
                try phrase(p, &w, p.rng.range(1, 3));
                try w.writeByte('\n');
            } else {
                for (0..p.rng.range(2, 4)) |_| try w.writeByte(@intCast(p.rng.range(0, 255)));
            }
            const n = @min(rest.len, @max(1, @min(rest.len, 512) / w.end) * w.end);
            for (rest[0..n], 0..) |*byte, i| byte.* = buf[i % w.end];
            rest = rest[n..];
        }
    }
}

const Language = struct {
    comment: []const u8,
    start: []const u8,
    signature: []const u8,
    local: []const u8,
    end: []const u8,
    variable: []const u8,
    string: []const u8,
    assign: []const u8 = " = ",
    local_assign: []const u8 = " = ",
    terminator: []const u8 = "\n",
};

fn syntax(ext: []const u8) Language {
    if (eq(u8, ext, ".lua")) return .{ .comment = "--", .start = "function ", .signature = "()\n", .local = "local ", .end = "end\n\n", .variable = "local ", .string = "local " };
    if (eq(u8, ext, ".sh")) return .{ .comment = "#", .start = "", .signature = "() {\n", .local = "", .end = "}\n\n", .variable = "", .string = "", .assign = "=", .local_assign = "=" };
    if (eq(u8, ext, ".rb")) return .{ .comment = "#", .start = "def ", .signature = "\n", .local = "", .end = "end\n\n", .variable = "", .string = "" };
    if (eq(u8, ext, ".go")) return .{ .comment = "//", .start = "func ", .signature = "() int {\n", .local = "", .end = "\treturn 0\n}\n\n", .variable = "var ", .string = "var ", .local_assign = " := " };
    if (eq(u8, ext, ".rs")) return .{ .comment = "//", .start = "fn ", .signature = "() -> i32 {\n", .local = "let ", .end = "\t0\n}\n\n", .variable = "let ", .string = "let ", .terminator = ";\n" };
    return .{ .comment = "//", .start = "int ", .signature = "() {\n", .local = "int ", .end = "\treturn 0;\n}\n\n", .variable = "int ", .string = "const char* ", .terminator = ";\n" };
}

fn identifier(p: *Planner, w: *Writer) !void {
    for (p.randomWord()) |ch| try w.writeByte(std.ascii.toLower(ch));
}

// @big_o {"function":"content.source","id":"blocks","n":"bytes","work":"characters generated","model":"O(n)"}
fn source(p: *Planner, w: *Writer, size: usize, ext: []const u8) !void {
    const lang = syntax(ext);
    const name = try p.generateFilename();
    for (name) |*ch| if (ch.* == ' ' or ch.* == '-' or ch.* == '.') {
        ch.* = '_';
    };
    try w.print("{s} {s}\n{s} Generated content for testing\n\n", .{ lang.comment, name, lang.comment });
    while (w.end < size) {
        switch (p.rng.range(1, 4)) {
            1 => {
                try w.writeAll(lang.start);
                try identifier(p, w);
                try w.writeByte('_');
                try identifier(p, w);
                try w.writeAll(lang.signature);
                for (0..p.rng.range(2, 8)) |_| {
                    try w.writeByte('\t');
                    try w.writeAll(lang.local);
                    try identifier(p, w);
                    try w.print("{s}{d}{s}", .{ lang.local_assign, p.rng.range(0, 999), lang.terminator });
                }
                try w.writeAll(lang.end);
                continue;
            },
            2 => for (0..p.rng.range(1, 5)) |_| {
                try w.print("{s} ", .{lang.comment});
                try phrase(p, w, p.rng.range(3, 10));
                try w.writeByte('\n');
            },
            3 => for (0..p.rng.range(1, 6)) |_| {
                try w.writeAll(lang.variable);
                try identifier(p, w);
                try w.print("{s}{d}{s}", .{ lang.assign, p.rng.range(0, 99999), lang.terminator });
            },
            else => for (0..p.rng.range(1, 4)) |_| {
                var buf: [512]u8 = undefined;
                var words = Writer.fixed(&buf);
                try phrase(p, &words, p.rng.range(2, 8));
                try w.writeAll(lang.string);
                try identifier(p, w);
                try w.print("_str{s}\"{s}\"{s}", .{ lang.assign, words.buffered(), lang.terminator });
            },
        }
        try w.writeByte('\n');
    }
}

// @big_o {"function":"content.pixels","id":"rgb","n":"pixels","work":"pixels filled","model":"O(n)"}
fn pixels(r: *core.Pcg32, size: u32, allocator: std.mem.Allocator) ![]u8 {
    const n = @max(1, size / 3);
    width = std.math.sqrt(n);
    height = n / width;
    const rgb = try allocator.alloc(u8, width * height * 3);
    const pattern = r.range(1, 4);
    if (pattern == 3) {
        for (rgb) |*byte| byte.* = @intCast(r.range(0, 255));
    } else if (pattern == 4) {
        const regions = r.range(3, 8);
        for (0..regions + 1) |i| {
            const x = if (i == 0) 0 else r.range(0, width - 1);
            const y = if (i == 0) 0 else r.range(0, height - 1);
            const dx = if (i == 0) width else r.range(1, @max(1, width / 2));
            const dy = if (i == 0) height else r.range(1, @max(1, height / 2));
            var color: [3]u8 = undefined;
            for (&color) |*c| c.* = @intCast(r.range(0, 255));
            for (y..@min(height, y + dy)) |row| {
                for (x..@min(width, x + dx)) |col| {
                    @memcpy(rgb[(row * width + col) * 3 ..][0..3], &color);
                }
            }
        }
    } else {
        const block = if (pattern == 2) r.range(4, 16) else 1;
        for (0..height) |y| {
            for (0..width) |x| {
                const pixel = rgb[(y * width + x) * 3 ..][0..3];
                if (pattern == 1) {
                    pixel[0] = @truncate(x * 255 / @max(1, width - 1) + r.range(0, 20));
                    pixel[1] = @truncate(y * 255 / @max(1, height - 1) + r.range(0, 20));
                    pixel[2] = @intCast(r.range(0, 255));
                } else {
                    const a = x / block;
                    const b = y / block;
                    pixel[0] = @truncate(a * 37 + b * 73 + r.range(0, 5));
                    pixel[1] = @truncate(a * 97 + b * 41 + r.range(0, 5));
                    pixel[2] = @truncate(a * 53 + b * 89 + r.range(0, 5));
                }
            }
        }
    }
    return rgb;
}
