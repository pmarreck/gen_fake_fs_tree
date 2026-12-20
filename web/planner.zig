const std = @import("std");
const core = @import("core");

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

// @big_o {"function":"planner.plan","id":"warm","n":"bounded entries","work":"records serialized","model":"O(n)"}
// Return a byte count, or zero on invalid limits or exhaustion. The next call
// reuses both buffers. The fixed dictionary contains only ASCII letters.
export fn plan(seed: u32, count: u32, depth: u32, kib: u32) usize {
    if (count < 1 or count > 32 or depth < 1 or depth > 5 or kib < 1 or kib > 1024) return 0;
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
        out.print("{d}\t{s}\n", .{ file.target_size, file.path }) catch return 0;
    }
    return out.end;
}
