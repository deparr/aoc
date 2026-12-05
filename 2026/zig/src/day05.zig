const std = @import("std");
const lib = @import("lib");
// const lib = @import("lib.zig");
const mem = std.mem;

const Action = union(enum) {
    oct,
    bksp,
    tr: lib.Pair(u8),
    mul: u32,
    div: u32,
    ent: u8,
};

const State = struct {
    presses: u16,
    digits: [4]u8,
    len: u8,

    const zero = State{ .digits = @splat('0'), .presses = 0, .len = 1 };

    fn clone(self: State) State {
        var new: State = undefined;
        @memcpy(&new.digits, &self.digits);
        new.presses = self.presses;
        new.len = self.len;
        return new;
    }

    fn oct(self: *State) void {
        const n = self.int();
        const needed = std.fmt.count("{o}", .{n});
        if (needed > 4) return;
        _ = std.fmt.bufPrint(&self.digits, "{o}", .{n}) catch unreachable;
        self.len = @intCast(needed);
    }

    fn bksp(self: *State) void {
        if (self.len == 1) {
            self.digits[0] = '0';
        } else {
            self.len -|= 1;
        }
    }

    fn tr(self: *State, rep: lib.Pair(u8)) void {
        for (0..self.len) |i| {
            if (self.digits[i] == rep.a) self.digits[i] = rep.b;
        }
    }

    fn mul(self: *State, n: u32) void {
        self.str(self.int() * n);
    }

    fn div(self: *State, n: u32) void {
        self.str(self.int() / n);
    }

    fn ent(self: *State, d: u8) void {
        if (self.len == 1 and self.digits[0] == '0') {
            self.digits[0] = d;
            return;
        }
        if (self.len >= 4) return;

        self.digits[self.len] = d;
        self.len += 1;
    }

    inline fn int(self: *const State) u32 {
        return std.fmt.parseInt(u32, self.digits[0..self.len], 10) catch unreachable;
    }

    fn str(self: *State, n: u32) void {
        if (n > 9999) return;
        @memset(&self.digits, '0');
        const printed = std.fmt.bufPrint(&self.digits, "{d}", .{n}) catch unreachable;
        self.len = @intCast(printed.len);
    }
};

const SearchContext = struct {
    gpa: mem.Allocator,
    res: *std.AutoHashMap(u32, void),
    actions: []const Action,
    limit: u32,
};

fn dfs(ctx: *SearchContext, state: State) !void {
    try ctx.res.put(state.int(), {});

    if (state.presses >= ctx.limit) return;

    for (ctx.actions) |action| {
        var new_state = state.clone();
        switch (action) {
            .oct => new_state.oct(),
            .bksp => new_state.bksp(),
            .tr => |tr| new_state.tr(tr),
            .mul => |n| new_state.mul(n),
            .div => |n| new_state.div(n),
            .ent => |d| new_state.ent(d),
        }
        new_state.presses += 1;
        if (ctx.limit > 100 and ctx.res.contains(new_state.int()))
            continue;

        try dfs(ctx, new_state);
    }
}

fn searchWithContext(gpa: mem.Allocator, actions: []const Action, limit: u32) !u32 {
    var res = std.AutoHashMap(u32, void).init(gpa);
    defer res.deinit();
    var search_ctx = SearchContext{
        .gpa = gpa,
        .actions = actions,
        .res = &res,
        .limit = limit,
    };

    try dfs(&search_ctx, .zero);

    var iter = res.keyIterator();
    var total: u32 = 0;
    while (iter.next()) |x| total += x.*;

    return total;
}

pub fn solve(ctx: *lib.Context) !void {
    var action_buf: [10]Action = undefined;
    var action_list = std.ArrayList(Action).initBuffer(&action_buf);
    const line = (try ctx.in.takeDelimiter('\n')).?;
    var i: usize = 0;
    while (mem.findScalarPos(u8, line, i, '[')) |btn_start| {
        const btn_end = mem.findScalarPos(u8, line, btn_start + 1, ']') orelse break;
        const btn_raw = line[btn_start + 1 .. btn_end];
        std.debug.assert(btn_raw.len > 0);

        const action: Action = switch (btn_raw[0]) {
            'o' => .oct,
            'b' => .bksp,
            '*' => .{ .mul = try std.fmt.parseInt(u32, btn_raw[1..], 10) },
            '/' => .{ .div = try std.fmt.parseInt(u32, btn_raw[1..], 10) },
            '0'...'9' => blk: {
                if (mem.find(u8, btn_raw, "->")) |_| {
                    break :blk .{ .tr = .{
                        .a = btn_raw[0],
                        .b = btn_raw[3],
                    } };
                }
                break :blk .{ .ent = btn_raw[0] };
            },
            else => unreachable,
        };
        action_list.appendAssumeCapacity(action);
        i = btn_end + 1;
    }

    const actions = action_list.items;
    const total_limit_3 = try searchWithContext(ctx.gpa, actions, 3);
    const total_unlimited = try searchWithContext(ctx.gpa, actions, std.math.maxInt(u32));

    try ctx.out.print("part_one: {d}\npart_two: {d}\n\n", .{
        total_limit_3,
        total_unlimited,
    });
}
