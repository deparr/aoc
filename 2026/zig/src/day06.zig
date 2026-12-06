const std = @import("std");
const lib = @import("lib");
const mem = std.mem;

const Node = struct {
    id: u32,
    edges: []u32,
};

const InterNode = struct {
    id: u32,
    edge_buf: [4]u32 = undefined,
    edge_count: u32 = 0,

    fn addEdge(self: *InterNode, other: u32) void {
        for (self.edges()) |id| {
            if (other == id) return;
        }

        self.edge_buf[self.edge_count] = other;
        self.edge_count += 1;
    }

    fn edges(self: *const InterNode) []const u32 {
        return self.edge_buf[0..self.edge_count];
    }
};

pub fn solve(ctx: *lib.Context) !void {
    var node_map: std.AutoHashMap(u32, InterNode) = .init(ctx.gpa);
    while (try ctx.in.takeDelimiter('\n')) |raw| {
        const line = lib.trimSpace(raw);
        const dash = mem.findScalar(u8, line, '-').?;

        const node_id = try std.fmt.parseInt(u32, line[0..dash], 10);
        if (!node_map.contains(node_id)) {
            const inter_node = InterNode{ .id = node_id };
            try node_map.put(node_id, inter_node);
        }

        const edges = line[dash + 1 ..];
        var iter = mem.tokenizeScalar(u8, edges, ',');
        while (iter.next()) |edge_raw| {
            const edge_id = try std.fmt.parseInt(u32, edge_raw, 10);
            var edge_node = node_map.getPtr(edge_id) orelse blk: {
                const inter_node = InterNode{ .id = edge_id };
                const entry = try node_map.getOrPut(edge_id);
                entry.value_ptr.* = inter_node;
                break :blk entry.value_ptr;
            };
            var node = node_map.getPtr(node_id).?;
            node.addEdge(edge_id);
            edge_node.addEdge(node_id);
        }
    }

    var corners: [4]u32 = undefined;
    var corner_len: u32 = 0;
    var graph = std.AutoHashMap(u32, []u32).init(ctx.gpa);
    try graph.ensureTotalCapacity(node_map.count());
    defer {
        var iter = graph.valueIterator();
        while (iter.next()) |node_list| ctx.gpa.free(node_list.*);
        graph.deinit();
    }
    {
        var iter = node_map.iterator();
        while (iter.next()) |entry| {
            const id = entry.key_ptr.*;
            const inter_node = entry.value_ptr;
            if (inter_node.edge_count == 2) {
                corners[corner_len] = id;
                corner_len += 1;
            }
            graph.putAssumeCapacity(id, try ctx.gpa.dupe(u32, inter_node.edges()));
        }
    }
    node_map.deinit();

    // grid is 41 x 41
    // reaching the center is 20 moves from side mid points
    var seen = std.AutoHashMap(u32, void).init(ctx.gpa);
    try seen.ensureTotalCapacity(graph.count());
    defer seen.deinit();
    var reachable1 = std.AutoHashMap(u32, void).init(ctx.gpa);
    try reachable1.ensureTotalCapacity(graph.count() / 2);
    defer reachable1.deinit();
    var search_context = SearchContext{
        .seen = &seen,
        .graph = &graph,
        .reachable = &reachable1,
        .max_depth = 20,
    };
    try seen.put(36, {});
    dfsAlongSide(&search_context, 36, 0);
    try ctx.out.print("first search reachable: {d}\n", .{ reachable1.count() });

    seen.clearRetainingCapacity();
    var reachable2 = std.AutoHashMap(u32, void).init(ctx.gpa);
    try reachable2.ensureTotalCapacity(graph.count() / 2);
    defer reachable2.deinit();
    search_context.reachable = &reachable2;

    try seen.put(389, {});
    dfsAlongSide(&search_context, 389, 0);
    try ctx.out.print("second search reachable: {d}\n", .{ reachable2.count() });
    {
        var iter = reachable1.keyIterator();
        while (iter.next()) |n1| {
            if (reachable2.contains(n1.*)) {
                try ctx.out.print("center candidate: {d}\n", .{ n1.* });
            }
        }
    }
}

const SearchContext = struct {
    seen: *std.AutoHashMap(u32, void),
    reachable: *std.AutoHashMap(u32, void),
    graph: *std.AutoHashMap(u32, []u32),
    max_depth: u32,
    // min_len: u32,
    // dest: u32,
};

fn dfsAlongSide(ctx: *SearchContext, node: u32, depth: u32) void {
    ctx.reachable.putAssumeCapacity(node, {});
    ctx.seen.putAssumeCapacity(node, {});
    if (depth >=  ctx.max_depth) {
        // std.debug.print("reachable prog: {d}\n", .{ ctx.reachable.count() });
        return;
    }
    for (ctx.graph.get(node).?) |edge| {
        const num_edge_edges = ctx.graph.get(edge).?.len;
        if (ctx.seen.contains(edge) or num_edge_edges != 4)
            continue;
        dfsAlongSide(ctx, edge, depth + 1);
        _ = ctx.seen.remove(edge);
    }
}

fn dfs(ctx: *SearchContext, node: u32, depth: u32) void {
    ctx.seen.put(node, {}) catch unreachable;
    if (depth == ctx.max_depth) {
        const node_edges = ctx.graph.get(node).?.len;
        if (node_edges != 4) return;
        std.debug.print("center candidate: {d}\n", .{node});
        ctx.reachable += 1;
        return;
    }
    // if (depth >= ctx.min_len) return;
    // if (node == ctx.dest) {
    //     ctx.min_len = @min(ctx.min_len, depth);
    //     return;
    // }
    for (ctx.graph.get(node).?) |edge| {
        if (ctx.seen.contains(edge))
            continue;
        dfs(ctx, edge, depth + 1);
    }
}
