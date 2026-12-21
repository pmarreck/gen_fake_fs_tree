// One worker owns one instance. Every name and payload stays in the input
// buffer until z7z finishes assembling the solid archive.
const std = @import("std");
const archive = @import("archive");
const limits = @import("limits.zig");

var input: [2 * 1024 * 1024]u8 = undefined;
var scratch: [40 * 1024 * 1024]u8 = undefined;
// Root, up to three directory attempts per depth level, files and manifest.
var files: [1 + 3 * limits.max_depth + limits.max_files + 1]archive.FileEntry = undefined;
var count: usize = 0;
var used: usize = 0;
var output: []const u8 = &.{};

export fn reserve(size: usize) usize {
    if (count >= files.len or size > input.len - used) return 0;
    return @intFromPtr(input[used..].ptr);
}

// @big_o {"function":"archive.add","id":"register","n":"payload bytes","work":"bytes hashed","model":"O(n)"}
export fn add(name_len: usize, data_len: usize) u64 {
    if (name_len == 0 or reserve(name_len) == 0 or data_len > input.len - used - name_len) return 0;
    const name = input[used..][0..name_len];
    used += name_len;
    const data = input[used..][0..data_len];
    used += data_len;
    files[count] = .{ .name = name, .data = data, .is_dir = data_len == 0 };
    count += 1;
    return std.hash.XxHash64.hash(0, data);
}

// @big_o {"function":"archive.compress","id":"solid","n":"input bytes","work":"bytes submitted to z7z","model":"O(n)"}
export fn compress() usize {
    if (count == 0) return 0;
    var pool = std.heap.FixedBufferAllocator.init(&scratch);
    output = archive.createWithOptions(files[0..count], .{
        .method = .lzma2,
        .level = 1,
        .thread_count = 1,
    }, pool.allocator()) catch return 0;
    return output.len;
}

export fn address() usize {
    return @intFromPtr(output.ptr);
}
