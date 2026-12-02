const std = @import("std");

pub fn main(init: std.process.Init) !void {
    const io = init.io;
    const src_dir = try std.Io.Dir.cwd().openDir(io, "src", .{ .iterate = true });
    defer src_dir.close(io);

    var iter = src_dir.iterateAssumeFirstIteration();

    var latest_day: usize = 0;
    while (try iter.next(io)) |entry| {
        if (entry.kind != .file)
            continue;
        if (!std.mem.startsWith(u8, entry.basename, "day"))
            continue;
        const dot_index = std.mem.indexOf(u8, entry.basename, ".zig") orelse continue;
        const day = try std.fmt.parseInt(usize, entry.basename[3..dot_index], 10);
        latest_day = @max(day, latest_day);
    }

    try std.Io.File.stdout().writer(io, &.{}).interface.print("{d}", .{latest_day});
}
