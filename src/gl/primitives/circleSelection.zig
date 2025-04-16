const std = @import("std");

const Primitive = @import("./index.zig").Primitive;
const intersperseAttributes = @import("./index.zig").intersperseAttributes;

const quadrant_start_factor = 4;
const layer_vertices = vertices: {
    // Ensure vertices divisible by required factors
    const factors =
        4   // quadrants
        * 2 // layers
        * quadrant_start_factor;

    var result = @max(64, factors * 2);
    result = @divFloor(result, factors) * factors;
    if (result == 0) {
        @compileError("Selection vertices must be at least " ++ std.fmt.comptimePrint("{d}", .{factors}));
    }

    break :vertices result;
};

// At least 0x.8 to be larger than the base primitive radius
const inner_radius = 0x.9A;
const stroke = 0x.0C;
const outer_radius = inner_radius + stroke;

pub const circle_selection = Primitive{
    .type = .triangles,
    .array = &intersperseAttributes(2, circle_selection: {
        const layer_quadrant_vertices = @divFloor(layer_vertices, 4);

        const radians_quarter = std.math.tau / 4.0;
        const iarc = std.math.tau / @as(comptime_float, layer_vertices);

        const quadrant_quads = layer_quadrant_vertices;
        const quadrant_start = @divFloor(quadrant_quads * (quadrant_start_factor - 1), quadrant_start_factor * 2);
        const quadrant_used_length = @divFloor(quadrant_quads, quadrant_start_factor);
        const quadrant_end = quadrant_start + quadrant_used_length;

        const vertices_per_quad = 4;
        const dimensions = 2;
        const quad_length = vertices_per_quad * dimensions;

        var position: [4 * quadrant_used_length * quad_length]f32 = undefined;
        for (0..4) |quadrant| {
            const quadrant_radians = @as(comptime_float, quadrant) * radians_quarter;
            var radians = quadrant_start * iarc + quadrant_radians;

            for (quadrant_start..quadrant_end) |i| {
                const i_f = @as(comptime_float, i);

                const next_radians = (i_f + 1.0) * iarc + quadrant_radians;
                defer radians = next_radians;

                const quadrant_i = quadrant * quadrant_used_length * quad_length;
                const quadrant_quad_i = (i - quadrant_start) * quad_length;
                const quad_i = quadrant_i + quadrant_quad_i;

                // 0
                position[quad_i + 0] = std.math.cos(radians) * inner_radius;
                position[quad_i + 1] = std.math.sin(radians) * inner_radius;

                // 1
                position[quad_i + 2] = std.math.cos(radians) * outer_radius;
                position[quad_i + 3] = std.math.sin(radians) * outer_radius;

                // 2
                position[quad_i + 4] = std.math.cos(next_radians) * inner_radius;
                position[quad_i + 5] = std.math.sin(next_radians) * inner_radius;

                // 3
                position[quad_i + 6] = std.math.cos(next_radians) * outer_radius;
                position[quad_i + 7] = std.math.sin(next_radians) * outer_radius;
            }
        }

        const const_position = position;
        break :circle_selection &const_position;
    }, null),
    .indices = circle_selection_indices: {
        const layer_quadrant_vertices = @divFloor(layer_vertices, 4);
        const quadrant_quads = layer_quadrant_vertices;
        const quadrant_start = @divFloor(quadrant_quads * (quadrant_start_factor - 1), quadrant_start_factor * 2);
        const quadrant_used_length = @divFloor(quadrant_quads, quadrant_start_factor);
        const quadrant_end = quadrant_start + quadrant_used_length;

        const indices_per_quad = 6;
        const quad_length = indices_per_quad;

        var data: [4 * quadrant_used_length * quad_length]u32 = undefined;
        for (0..4) |quadrant| for (quadrant_start..quadrant_end) |i| {
            const quadrant_i = quadrant * quadrant_used_length * quad_length;
            const quadrant_quad_i = (i - quadrant_start) * quad_length;
            const quad_i = quadrant_i + quadrant_quad_i;
            const index_offset = @divFloor(quad_i, 3) * 2;
            data[quad_i + 0] = index_offset + 0;
            data[quad_i + 1] = index_offset + 1;
            data[quad_i + 2] = index_offset + 2;
            data[quad_i + 3] = index_offset + 2;
            data[quad_i + 4] = index_offset + 1;
            data[quad_i + 5] = index_offset + 3;
        };

        const const_data = data;
        break :circle_selection_indices &const_data;
    },
};
