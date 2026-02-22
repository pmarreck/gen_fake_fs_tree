const std = @import("std");
const core = @import("core");

fn usage() !void {
	try std.fs.File.stderr().writeAll("Usage: gen-fake-tree-zig-parse <seed|size> <value>\n");
}

pub fn main() !void {
	var gpa = std.heap.GeneralPurposeAllocator(.{}){};
	defer _ = gpa.deinit();
	const allocator = gpa.allocator();

	const args = try std.process.argsAlloc(allocator);
	defer std.process.argsFree(allocator, args);

	if (args.len != 3) {
		try usage();
		std.process.exit(2);
	}

	const mode = args[1];
	const value = args[2];

	if (std.mem.eql(u8, mode, "seed")) {
		const parsed_seed = core.parseSeed(value) catch {
			std.process.exit(1);
		};
		var out_buf: [32]u8 = undefined;
		const out = try std.fmt.bufPrint(&out_buf, "{d}\n", .{parsed_seed});
		try std.fs.File.stdout().writeAll(out);
		return;
	}

	if (std.mem.eql(u8, mode, "size")) {
		const parsed_size = core.parseSize(value) catch {
			std.process.exit(1);
		};
		var out_buf: [32]u8 = undefined;
		const out = try std.fmt.bufPrint(&out_buf, "{d}\n", .{parsed_size});
		try std.fs.File.stdout().writeAll(out);
		return;
	}

	try usage();
	std.process.exit(2);
}
