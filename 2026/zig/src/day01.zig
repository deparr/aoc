const std = @import("std");
const adlib = @import("adlib.zig");


fn solve(input: *std.Io.Reader) ! struct{u32, u32} {
    var pair_buf: [1000]adlib.PairU32 = undefined;
    var pairs = std.ArrayList(adlib.PairU32).initBuffer(&pair_buf);
    lines: while (try input.takeDelimiter('\n')) |raw_line| {
        const line = std.mem.trim(u8, raw_line, &std.ascii.whitespace);
        const id = try std.fmt.parseInt(u32, line, 10);
        for (pairs.items) |*p| {
            if (p.a == id) {
                p.b += 1;
                continue :lines;
            }
        }
        pairs.append(.failing, .{ .a = id, .b = 1 }) catch unreachable;
    }

    std.mem.sort(adlib.PairU32, pairs.items, {}, adlib.PairU32.lessThanB);

    var mcp: u32 = 1;
    var lcp: u32 = 1;
    for (pairs.items, 1..) |p, i| {
        mcp *= pairs.items[pairs.items.len - i].a;
        lcp *= p.a;
        if (i == 3) break;
    }

    return .{ mcp, lcp };
}

pub fn main() !void {
    var threaded = std.Io.Threaded.init(std.mem.Allocator.failing, .{});
    const io = threaded.io();
    var buf: [4096]u8 = undefined; 
    const input = try adlib.inputFile("1", io);
    var reader = input.reader(io, &buf);
    const res_1, const res_2 = try solve(&reader.interface);
    std.debug.print("part one: {d}\npart two: {d}\n\n", .{ res_1, res_2 });
    input.close(io);
}

