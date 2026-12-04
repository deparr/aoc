const std = @import("std");
const day = @import("day");
const lib = @import("lib");

pub fn main(init: std.process.Init) !void {
    const io = init.io;
    const gpa = init.gpa;
    const arena = init.arena;
    const args = try init.minimal.args.toSlice(arena.allocator());
    var close_input = false;
    const input_file = blk: {
        if (args.len > 1) {
            close_input = true;
            break :blk try std.Io.Dir.cwd().openFile(io, args[1], .{});
        }
        break :blk std.Io.File.stdin();
    };
    defer if (close_input) input_file.close(io);

    var inbuf: [4096]u8 = undefined;
    var outbuf: [512]u8 = undefined;

    var in = input_file.reader(io, &inbuf);
    var out = std.Io.File.stdout().writer(io, &outbuf);

    var ctx = lib.Context.init(io, gpa, &in.interface, &out.interface, &in);
    defer ctx.deinit();

    if (@hasDecl(day, "solve")) {
        try day.solve(&ctx);
    } else {
        try day.partOne(&ctx);
        try ctx.rewind();
        try day.partTwo(&ctx);
    }

    try ctx.out.flush();
}
