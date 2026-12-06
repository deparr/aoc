const std = @import("std");
const Allocator = std.mem.Allocator;
const mem = std.mem;
const Io = std.Io;

var iobuf: [4096]u8 = undefined;
var inbuf: [4096]u8 = undefined;
var outbuf: [512]u8 = undefined;

pub const Context = struct {
    io: Io,
    gpa: Allocator,
    arena: std.heap.ArenaAllocator,
    in: *Io.Reader,
    out: *Io.Writer,
    file_in: *Io.File.Reader,

    pub fn init(io: Io, gpa: Allocator, in: *Io.Reader, out: *Io.Writer, file_in: *Io.File.Reader) Context {
        return .{
            .io = io,
            .gpa = gpa,
            .arena = .init(gpa),
            .in = in,
            .out = out,
            .file_in = file_in,
        };
    }

    pub fn deinit(self: *Context) void {
        self.arena.deinit();
        self.* = undefined;
    }

    pub fn rewind(self: *Context) !void {
        return self.file_in.seekTo(0);
    }

    pub fn collectGrid(self: *Context) ![][]u8 {
        return streamGrid(self.gpa, self.in);
    }

    const Input = struct {
        handle: Io.File,
        file_reader: Io.File.Reader,
    };
};

pub fn makeGrid(gpa: Allocator, input: []const u8) ![][]u8 {
    var grid: std.ArrayList([]const u8) = try .initCapacity(gpa, mem.count(u8, input, "\n"));
    var line_it = mem.tokenizeScalar(u8, input, '\n');
    while (line_it.next()) |line| {
        std.debug.assert(line.len > 0);
        const trimmed = mem.trim(u8, line, "\n\r");
        grid.appendAssumeCapacity(trimmed);
    }

    return @ptrCast(try grid.toOwnedSlice(gpa));
}

pub fn streamGrid(gpa: Allocator, stream: *std.Io.Reader) ![][]u8 {
    var grid: std.ArrayList([]u8) = try .initCapacity(gpa, 100);
    while (try stream.takeDelimiter('\n')) |line| {
        std.debug.assert(line.len > 0);
        const trimmed = mem.trim(u8, line, "\n\r");
        try grid.append(gpa, try gpa.dupe(u8, trimmed));
    }

    return try grid.toOwnedSlice(gpa);
}

pub fn freeGrid(gpa: Allocator, grid: [][]u8) void {
    for (grid) |row| gpa.free(row);
    gpa.free(grid);
}

pub fn dumpGrid(grid: [][]u8) void {
    for (grid) |row| {
        std.debug.print(".{{ ", .{});
        for (row) |byte| std.debug.print("{c}", .{byte});
        std.debug.print(" }}\n", .{});
    }
}

pub fn trimSpace(raw: []const u8) []const u8 {
    return mem.trim(u8, raw, &std.ascii.whitespace);
}

pub fn Pair(comptime T: type) type {
    return struct {
        a: T,
        b: T,

        const Self = @This();

        pub fn lessThanA(ctx: void, l: Self, r: Self) bool {
            _ = ctx;
            return l.a < r.a;
        }

        pub fn lessThanB(ctx: void, l: Self, r: Self) bool {
            _ = ctx;
            return l.b < r.b;
        }
    };
}

pub const PairU32 = Pair(u32);
pub const PairU64 = Pair(u64);

pub fn Queue(comptime T: type) type {
    return struct {
        front: usize,
        back: usize,
        buffer: []T,
        allocator: Allocator,

        const Self = @This();
        const empty: Self = .{ .front = 0, .back = 0, .buffer = &.{} };

        pub fn initCapacity(gpa: Allocator, capacity: usize) !Self {
            const buf = try gpa.alloc(T, capacity);

            return .{
                .front = 0,
                .back = 0,
                .buffer = buf,
                .allocator = gpa,
            };
        }

        pub fn pop(self: *Self) ?T {
            if (self.isEmpty()) return null;
            const value = self.buffer[self.mask(self.front)];
            self.front = self.mask2(self.front + 1);
            return value;
        }

        pub fn push(self: *Self, v: T) void {
            if (self.isFull()) {
                self.resize();
            }
            self.buffer[self.mask(self.back)] = v;
            self.back = self.mask2(self.back + 1);
        }

        pub fn mask(self: Self, index: usize) usize {
            return index % self.buffer.len;
        }

        pub fn mask2(self: Self, index: usize) usize {
            return index % (2 * self.buffer.len);
        }

        pub fn len(self: Self) usize {
            const wrap_offset = 2 * self.buffer.len * @intFromBool(self.back < self.front);
            const adjusted_back = self.back + wrap_offset;
            return adjusted_back - self.front;
        }

        pub fn isFull(self: Self) bool {
            return self.mask2(self.back + self.buffer.len) == self.front;
        }

        pub fn isEmpty(self: Self) bool {
            return self.front == self.back;
        }

        pub fn resize(self: *Self) void {
            const new_len = self.buffer.len * 9 / 5;
            var new_buffer = self.allocator.alloc(T, new_len) catch unreachable;
            const front = self.front;
            const back = self.back % (self.buffer.len + 1);
            const first = if (back < front) self.buffer[front..] else self.buffer[front..back];
            const second = if (back < front) self.buffer[0..back] else &.{};
            @memcpy(new_buffer[0..first.len], first);
            @memcpy(new_buffer[first.len .. first.len + second.len], second);
            self.front = 0;
            self.back = first.len + second.len;
            self.allocator.free(self.buffer);
            self.buffer = new_buffer;
        }

        pub fn clear(self: *Self) void {
            self.front = 0;
            self.back = 0;
        }

        pub fn deinit(self: *Self) void {
            self.allocator.free(self.buffer);
            self.* = undefined;
        }
    };
}

test Queue {
    var queue = try Queue(u8).initCapacity(std.testing.allocator, 5);
    queue.push(1);
    queue.push(2);
    queue.push(3);
    queue.push(4);
    queue.push(5);
    try std.testing.expect(mem.eql(u8, queue.buffer, &.{ 1, 2, 3, 4, 5 }));
    queue.push(6);
    try std.testing.expectEqual(9, queue.buffer.len);
    try std.testing.expectEqualSlices(u8, &.{ 1, 2, 3, 4, 5, 6 }, queue.buffer[queue.front..queue.back]);
    queue.deinit();

    // resize
}

pub fn sum(items: []const u32) u32 {
    var acc: u32 = 0;
    for (items) |x| acc += x;
    return acc;
}

fn accInit(Q: type) Q {
    return switch (@typeInfo(Q)) {
        .int, .float => 0,
        .@"struct" => |info| blk: {
            for (info.field_attrs) |field| {
                if (field.default_value_ptr == null) {
                    @compileError("struct must be default initializable, or pass `acc_init`");
                }
            }
            break :blk .{};
        },
        else => @compileError("can't fold over acc type: " ++ @typeName(Q)),
    };
}

pub fn fold(
    comptime T: type,
    items: []const T,
    comptime Q: type,
    comptime accFn: fn (x: T, i: usize, acc: Q) Q,
    acc_init: ?Q,
) Q {
    var acc = if (acc_init) |user_init|
        user_init
    else
        accInit(Q);

    for (items, 0..) |x, i| {
        acc = accFn(x, i, acc);
    }
    return acc;
}

pub fn foldRight(
    comptime T: type,
    items: []const T,
    comptime Q: type,
    comptime accFn: fn (x: T, i: usize, acc: Q) Q,
    acc_init: ?Q,
) Q {
    var acc = if (acc_init) |user_init|
        user_init
    else
        accInit(Q);

    var i: usize = items.len;
    while (i > 0) : (i -= 1) {
        acc = accFn(items[i - 1], i - 1, acc);
    }
    return acc;
}

pub fn any(
    comptime T: type,
    items: []const T,
    comptime pred: fn (x: T, i: usize) bool,
) struct { bool, usize } {
    for (items, 0..) |x, i| {
        if (pred(x, i)) return .{ true, i };
    }
    return .{ false, 0 };
}

pub fn all(
    comptime T: type,
    items: []const T,
    comptime pred: fn (x: T, i: usize) bool,
) bool {
    for (items, 0..) |x, i| {
        if (!pred(x, i)) return false;
    }
    return true;
}

pub fn count(
    comptime T: type,
    items: []const T,
    comptime pred: fn (x: T, i: usize) bool,
) usize {
    var acc: usize = 0;
    for (items, 0..) |x, i| {
        acc += @intFromBool(pred(x, i));
    }
    return acc;
}
