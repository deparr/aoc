const std = @import("std");
const lib = @import("lib");
const mem = std.mem;

pub fn solve(ctx: *lib.Context) !void {
    var pair_buf: [1000]lib.PairU32 = undefined;
    var pairs = std.ArrayList(lib.PairU32).initBuffer(&pair_buf);
    lines: while (try ctx.in.takeDelimiter('\n')) |raw_line| {
        const line = mem.trim(u8, raw_line, &std.ascii.whitespace);
        const id = try std.fmt.parseInt(u32, line, 10);
        for (pairs.items) |*p| {
            if (p.a == id) {
                p.b += 1;
                continue :lines;
            }
        }
        pairs.append(.failing, .{ .a = id, .b = 1 }) catch unreachable;
    }

    mem.sort(lib.PairU32, pairs.items, {}, lib.PairU32.lessThanB);

    const lci = pairs.items[0..3];
    const mci = pairs.items[pairs.items.len - 3 ..];
    const accFn = struct {
        fn accFn(x: lib.PairU32, i: usize, acc: u32) u32 {
            _ = i;
            return x.a * acc;
        }
    }.accFn;
    const lcp = lib.fold(lib.PairU32, lci, u32, accFn, 1);
    const mcp = lib.fold(lib.PairU32, mci, u32, accFn, 1);

    try ctx.out.print("part_one: {d}\npart_two: {d}\n\n", .{ mcp, lcp });
}
