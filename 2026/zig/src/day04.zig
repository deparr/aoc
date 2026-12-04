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

inline fn incColor(b: u8) struct { u8, bool } {
    const res: u8 = switch (b) {
        'r' => 'o',
        'o' => 'y',
        'y' => 'g',
        'g' => 'b',
        'b' => 'v',
        'v' => 'r',
        else => unreachable,
    };

    return .{ res, b == 'v' };
}

fn findShortestRepeatPattern(barcode: []const u8) u32 {
    std.debug.assert(barcode.len > 1);

    var len: usize = 2;
    while (len < barcode.len) : (len += 1) {
        const pat = barcode[0..len];
        // std.debug.print("checking pat: {s}\n", .{ pat });
        var r = len;
        const satisfies = blk: {
            while (r < barcode.len) : (r += len) {
                const str = barcode[r..@min(r + len, barcode.len)];
                // std.debug.print("  {s}\n", .{ str });
                if (!mem.startsWith(u8, pat, str)) break :blk false;
            }
            break :blk true;
        };

        if (satisfies) return @intCast(len);
    }

    return @intCast(len);
}

fn partOne(input: *std.Io.Reader) !u32 {
    var instructions: u32 = 0;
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

        if (wildcards == barcode.len or known_colors == 1) {
            instructions += 1;
            continue;
        }

        if (wildcards == 0) {
            const pat_len = findShortestRepeatPattern(barcode);
            instructions += pat_len;
            continue;
        }

        var wildcard_idx_buf: [12]usize = undefined;
        var wildcard_idx = wildcard_idx_buf[0..wildcards];
        var barcode2_buf: [12]u8 = undefined;
        var barcode2 = barcode2_buf[0..barcode.len];
        @memcpy(barcode2, barcode);

        {
            var i: usize = 1;
            for (barcode2, 0..) |*c, j| {
                if (c.* == '?') {
                    c.* = 'r';
                    wildcard_idx[wildcard_idx.len - i] = j;
                    i += 1;
                }
            }
        }

        const num_iters = @max(6, try std.math.powi(usize, wildcards, 6));
        var min_len: u32 = std.math.maxInt(u32);
        for (0..num_iters) |_| {
            min_len = @min(min_len, findShortestRepeatPattern(barcode2));

            for (wildcard_idx) |i| {
                const res, const overflow = incColor(barcode2[i]);
                barcode2[i] = res;
                if (!overflow) break;
            }
        }

        instructions += min_len;
    }
    return instructions;
}

fn partTwo(input: *std.Io.Reader) !u32 {
    const barcode = blk: {
        var barcode_list = try std.ArrayList(u8).initCapacity(adlib.allocator, 4096);
        defer barcode_list.deinit(adlib.allocator);
        while (try input.takeDelimiter('\n')) |raw| {
            const line = std.mem.trim(u8, raw, &std.ascii.whitespace);
            try barcode_list.appendSlice(adlib.allocator, line);
        }
        break :blk try barcode_list.toOwnedSlice(adlib.allocator);
    };

    const instructions = blk: {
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
    };
    return instructions;
}

pub fn main() !void {
    var threaded = std.Io.Threaded.init(.failing, .{});
    const io = threaded.io();
    var buf: [4096]u8 = undefined;
    const input = try adlib.inputFile("4", io);
    var reader = input.reader(io, &buf);
    // const res_1 = try partOne(&reader.interface);
    const res_1 = 0;
    try reader.seekTo(0);
    const res_2 = try partTwo(&reader.interface);
    std.debug.print("part one: {d}\npart two: {d}\n\n", .{ res_1, res_2 });
    input.close(io);
}
