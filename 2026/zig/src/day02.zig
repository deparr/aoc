const std = @import("std");
const lib = @import("lib");
const mem = std.mem;

fn wpOrd(b: u8) u32 {
    return switch (b) {
        'r' => 1,
        'o' => 2,
        'y' => 3,
        'g' => 4,
        'b' => 5,
        'v' => 6,
        else => unreachable,
    };
}

fn wpDistance(from: u8, to: u8) u32 {
    return if (from == to) 6 else blk: {
        const prev_ord = wpOrd(from);
        const from_ord = wpOrd(to);
        break :blk if (prev_ord > from_ord) 6 - prev_ord + from_ord else from_ord - prev_ord;
    };
}

pub fn partOne(ctx: *lib.Context) !void {
    var buf: [2048]u8 = undefined;
    const len = try ctx.in.readSliceShort(&buf);
    var prog: []const u8 = buf[0..len];
    prog = mem.trim(u8, prog, &std.ascii.whitespace);

    var prev: u8 = 'r';
    var distance: u32 = 0;
    for (prog) |wp| {
        distance += wpDistance(prev, wp);
        prev = wp;
    }

    return ctx.out.print("part_one: {d}\n", .{ distance });
}

fn nextFurthestWayPoint(from: u8, counts: []lib.PairU32) ?*lib.PairU32 {
    var max: ?*lib.PairU32 = null;
    var max_dist: u32 = 0;
    for (counts) |*wp| {
        const to: u8 = @intCast(wp.a);
        if (wp.b > 0 and wpDistance(from, to) > max_dist) {
            max_dist = wpDistance(from, to);
            max = wp;
        }
    }

    return max;
}

pub fn partTwo(ctx: *lib.Context) !void {
    var buf: [2048]u8 = undefined;
    const len = try ctx.in.readSliceShort(&buf);
    var prog: []const u8 = buf[0..len];
    prog = mem.trim(u8, prog, &std.ascii.whitespace);

    var counts: [6]lib.PairU32 = @splat(.{ .a = 0, .b = 0 });
    for (prog) |wp| {
        const ord = wpOrd(wp) - 1;
        counts[ord].a = wp;
        counts[ord].b += 1;
    }

    var prev: u8 = 'r';
    var distance: u32 = 0;

    while (nextFurthestWayPoint(prev, &counts)) |wp| {
        distance += wpDistance(prev, @intCast(wp.a));
        distance += 6 * (wp.b -| 1);

        wp.b = 0;
        prev = @intCast(wp.a);
    }

    // closed form solution
    // assuming each color is in the program
    // moving to a new color is always len five, times five transitions (twenty five)
    // every other move will be full six len
    //
    // so (prog.len minus five) times 6 plus twenty-five
    try ctx.out.print("closed form: {d}\n", .{(prog.len - 5) * 6 + 25});
    return ctx.out.print("part_two: {d}\n\n", .{ distance });
}
