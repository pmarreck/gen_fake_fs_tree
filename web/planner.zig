const std = @import("std");
const core = @import("core");
const limits = @import("limits.zig");

const content = @import("content.zig");
var scratch: [4 * 1024 * 1024]u8 = undefined;
var stream: core.Pcg32 = undefined;
var pending: []const core.NamePlanner.FileSpec = &.{};
var payload: []const u8 = &.{};

const dictionary = @embedFile("dictionary.txt");
var words: [dictionary.len / 2 + 1][]const u8 = undefined;
var used: usize = 0;
var arena: [512 * 1024]u8 = undefined;
var output: [64 * 1024]u8 = undefined;

// @big_o {"function":"planner.indexWords","id":"cold","n":"dictionary bytes","work":"bytes scanned","model":"O(n)"}
fn indexWords() void {
    var lines = std.mem.tokenizeScalar(u8, dictionary, '\n');
    while (lines.next()) |line| {
        const word = core.trimAsciiWhitespace(line);
        if (word.len == 0 or word[0] == '#') continue;
        words[used] = word;
        used += 1;
    }
}

export fn address() usize {
    return @intFromPtr(&output);
}

export fn maxFiles() u32 {
    return limits.max_files;
}

// The port writes a bounded seed token at address() before planning. Keep the
// CLI's decimal and hexadecimal interpretation, including bare hex strings.
export fn parseSeed(len: usize) i64 {
    if (len == 0 or len > 32) return -1;
    const value = core.parseSeed(output[0..len]) catch return -1;
    if (value > std.math.maxInt(u32)) return -1;
    return @intCast(value);
}

// @big_o {"function":"planner.plan","id":"warm","n":"bounded entries","work":"records serialized","model":"O(n)"}
// Return a byte count, or zero on invalid limits or exhaustion. The next call
// reuses both buffers. The fixed dictionary contains only ASCII letters.
export fn plan(seed: u32, count: u32, depth: u32, kib: u32) usize {
    pending = &.{};
    if (count < 1 or count > limits.max_files or depth < 1 or depth > limits.max_depth or kib < 1 or kib > 1024) return 0;
    if (used == 0) indexWords();
    var pool = std.heap.FixedBufferAllocator.init(&arena);
    var rng = core.Pcg32.init(seed);
    var planner = core.NamePlanner.init(pool.allocator(), &rng, words[0..used]);
    const dirs = planner.planDirectoryStructure(depth) catch return 0;
    const files = planner.planFiles(dirs, count, kib * 1024) catch return 0;
    var out = std.Io.Writer.fixed(&output);
    for (dirs[1..]) |dir| {
        out.print("0\t{s}/\n", .{dir}) catch return 0;
    }
    for (files) |file| {
        out.print("{d}\t{s}\t{s}\n", .{ file.target_size, file.path, file.category }) catch return 0;
    }
    stream = rng;
    pending = files;
    return out.end;
}

// @big_o {"function":"planner.nextFile","id":"materialize","n":"target bytes","work":"output bytes","model":"O(n)"}
// The payload remains valid until the next call. Directories have no payload.
export fn nextFile() usize {
    if (pending.len == 0) return 0;
    var pool = std.heap.FixedBufferAllocator.init(&scratch);
    var p = core.NamePlanner.init(pool.allocator(), &stream, words[0..used]);
    payload = content.make(&p, pending[0]) catch return 0;
    pending = pending[1..];
    return payload.len;
}

export fn dataAddress() usize {
    return @intFromPtr(payload.ptr);
}

export fn imageWidth() u32 {
    return content.width;
}

export fn imageHeight() u32 {
    return content.height;
}
