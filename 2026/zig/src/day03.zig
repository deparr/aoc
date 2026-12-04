const std = @import("std");
const lib = @import("lib");

fn countSquares(grid: [][]u8) u32 {
    var squares: u32 = 0;

    // just be dumb and check if each spot can be a top left corner
    for (0..grid.len) |y| {
        for (0..grid[0].len) |x| {
            if (grid[y][x] != '#') continue;

            const min_bound = @min(grid[0].len - x, grid.len - y);
            for (1..min_bound) |offset| {
                if (grid[y + offset][x + offset] == '#') {
                    squares += @intFromBool(
                        grid[y][x + offset] == '#' and
                            grid[y + offset][x] == '#',
                    );
                }
            }
        }
    }

    return squares;
}

fn countRotatedSquares(grid: [][]u8) u32 {
    var squares: u32 = 0;

    const rbound = grid[0].len - 1;

    for (0..grid.len) |y| {
        for (0..grid[0].len) |x| {
            if (grid[y][x] != '#') continue;

            const b_offset_bound = grid.len - y;
            const r_offset_bound = rbound - x;

            for (1..b_offset_bound) |offset| {
                const inner_bound = offset -| r_offset_bound;
                const outer_bound = @min(offset - 1, x) + 1;

                for (inner_bound..outer_bound) |offset_b| {
                    const offset_r = offset - offset_b;
                    squares += @intFromBool(
                        grid[y + offset_b][x + offset_r] == '#' and
                            grid[y + offset_r][x - offset_b] == '#' and
                            grid[y + offset_r + offset_b][x - offset_b + offset_r] == '#',
                    );
                }
            }
        }
    }

    return squares;
}

pub fn solve(ctx: *lib.Context) !void {
    const grid = try ctx.collectGrid();
    defer lib.freeGrid(ctx.gpa, grid);
    const squares = countSquares(grid);
    const rotated_squares = countRotatedSquares(grid);
    try ctx.out.print("part_one: {d}\npart_two: {d}\n\n", .{ squares, rotated_squares });
}
