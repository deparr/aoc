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
    digits: std.ArrayList(u8),
    presses: u64,

    fn deinit(self: State, gpa: mem.Allocator) void {
        self.digits.deinit(gpa);
    }

    fn clone(self: State, gpa: mem.Allocator) !State {
        const cloned = try self.digits.clone(gpa);
        return .{ .digits = cloned, .presses = self.presses };
    }

    fn oct(self: *State, gpa: mem.Allocator) !void {
        const n = self.int();
        const needed = std.fmt.count("{o}", .{n});
        if (needed > 4) return;
        try self.digits.ensureTotalCapacity(gpa, needed);
        self.digits.expandToCapacity();
        const printed = try std.fmt.bufPrint(self.digits.items, "{o}", .{n});
        self.digits.items = printed;
    }

    fn bksp(self: *State) void {
        if (self.digits.items.len == 1) {
            self.digits.items[0] = '0';
        } else {
            self.digits.items = self.digits.items[0 .. self.digits.items.len - 1];
        }
    }

    fn tr(self: *State, rep: lib.Pair(u8)) void {
        for (self.digits.items) |*x| {
            if (x.* == rep.a) x.* = rep.b;
        }
    }

    fn mul(self: *State, n: u32) !void {
        self.str(self.int() * n);
    }

    fn div(self: *State, n: u32) !void {
        self.str(self.int() / n);
    }

    fn ent(self: *State, gpa: mem.Allocator, d: u8) !void {
        if (self.digits.items.len == 1 and self.digits.items[0] == '0') {
            self.digits.items[0] = d;
            return;
        }
        if (self.digits.items.len >= 4) return;
        return self.digits.append(gpa, d);
    }

    inline fn int(self: *const State) u32 {
        return std.fmt.parseInt(u32, self.digits.items, 10) catch unreachable;
    }

    fn str(self: *State, n: u32) void {
        if (n > 9999) return;
        self.digits.expandToCapacity();
        @memset(self.digits.items, 0);
        const printed = std.fmt.bufPrint(self.digits.items, "{d}", .{n}) catch unreachable;
        self.digits.items = printed;
    }
};

const SearchContext = struct {
    gpa: mem.Allocator,
    arena: mem.Allocator,
    res: *std.AutoHashMap(u32, void),
    actions: []const Action,
    limit: u32,
};

fn dfs(ctx: *SearchContext, state: State) !void {
    try ctx.res.put(state.int(), {});

    if (state.presses >= ctx.limit) return;

    for (ctx.actions) |action| {
        var new_state = try state.clone(ctx.arena);
        switch (action) {
            .oct => try new_state.oct(ctx.arena),
            .bksp => new_state.bksp(),
            .tr => |tr| new_state.tr(tr),
            .mul => |n| try new_state.mul(n),
            .div => |n| try new_state.div(n),
            .ent => |d| try new_state.ent(ctx.arena, d),
        }
        new_state.presses += 1;
        if (ctx.limit > 100 and ctx.res.contains(new_state.int()))
            continue;

        dfs(ctx, new_state) catch unreachable;
    }
}

fn searchWithContext(gpa: mem.Allocator, actions: []const Action, limit: u32) !u32 {
    var res = std.AutoHashMap(u32, void).init(gpa);
    defer res.deinit();
    var search_arena = std.heap.ArenaAllocator.init(gpa);
    var search_ctx = SearchContext{
        .gpa = gpa,
        .arena = search_arena.allocator(),
        .actions = actions,
        .res = &res,
        .limit = limit,
    };

    var start_digits = try std.ArrayList(u8).initCapacity(search_arena.allocator(), 20);
    start_digits.appendAssumeCapacity('0');
    const start_state = State{ .digits = start_digits, .presses = 0 };

    try dfs(&search_ctx, start_state);

    search_arena.deinit();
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
