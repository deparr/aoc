const std = @import("std");
const adlib = @import("adlib.zig");
const mem = std.mem;

inline fn colorOrd(b: u8) u32 {
    return switch (b) {
        'r' => 0,
        'o' => 1,
        'y' => 2,
        'g' => 3,
        'b' => 4,
        'v' => 5,
        else => unreachable,
    };
}

fn shortestPeriod(barcode: []const u8) u32 {
    const period_len: usize = blk: {
        ploop: for (1..barcode.len) |p| {
            for (0..p) |g_offset| {
                var color: u8 = '?';
                var i = g_offset;
                while (i < barcode.len) : (i += p) {
                    const next = barcode[i];
                    if (color != next and (next == '?') == (color == '?'))
                        continue :ploop;
                    if (color == '?' and next != '?')
                        color = next;
                }
            }
            break :blk p;
        }
        break :blk barcode.len;
    };
    return @intCast(period_len);
}

fn solve(input: *std.Io.Reader) !struct { u32, u32 } {
    var instructions: u32 = 0;
    var mega_barcode_list = try std.ArrayList(u8).initCapacity(adlib.allocator, 20000);
    defer mega_barcode_list.deinit(adlib.allocator);

    while (try input.takeDelimiter('\n')) |raw| {
        const barcode = std.mem.trim(u8, raw, &std.ascii.whitespace);
        const wildcards = mem.countScalar(u8, barcode, '?');
        var colors: [6]adlib.PairU32 = @splat(.{ .a = 0, .b = 0 });
        var known_colors: u32 = 0;
        for (barcode) |c| {
            if (c == '?') continue;
            const ord = colorOrd(c);
            if (colors[ord].b == 0) known_colors += 1;
            colors[ord].a = c;
            colors[ord].b += 1;
        }

        mega_barcode_list.appendSliceAssumeCapacity(barcode);

        instructions += if (wildcards == barcode.len or known_colors == 1)
            1
        else
            shortestPeriod(barcode);
    }

    const mega_barcode = mega_barcode_list.items;
    const mega_instructions = shortestPeriod(mega_barcode);

    return .{ instructions, mega_instructions };
}

pub fn main() !void {
    var threaded = std.Io.Threaded.init(.failing, .{});
    const io = threaded.io();
    var buf: [4096]u8 = undefined;
    const input = try adlib.inputFile("4", io);
    var reader = input.reader(io, &buf);
    const res_1, const res_2 = try solve(&reader.interface);
    std.debug.print("part one: {d}\npart two: {d}\n\n", .{ res_1, res_2 });
    input.close(io);
}
