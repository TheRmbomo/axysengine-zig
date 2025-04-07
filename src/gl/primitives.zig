const std = @import("std");
const gl = @import("gl");

pub const Primitive = struct {
    dimensions: u8 = 2,
    type: gl.PrimitiveType,
    array: []const f32,
    indices: []const u32,
    usage: gl.BufferUsage = .static_draw,
};

fn intersperseAttributes(
    dimensions: u8,
    position: []const f32,
    maybe_texture: ?[]const f32,
) [position.len + position.len / dimensions * 2]f32 {
    const stride = dimensions + 2;

    if (@rem(position.len, dimensions) != 0) {
        @compileError("Invalid dimensions");
    }

    if (maybe_texture) |texture| if (@rem(texture.len, 2) != 0) {
        @compileError("Invalid texture stride");
    };

    const items = @divFloor(position.len, dimensions);

    if (maybe_texture) |texture| if (texture.len != items * 2) {
        @compileError("Invalid length of texture array.");
    };

    var result: [items*stride]f32 = undefined;
    for (0..items) |i| {
        for (0..dimensions) |d| {
            result[i*stride + d] = position[i*dimensions + d];
        }

        for (0..2) |t| {
            if (maybe_texture) |texture| {
                result[i*stride + dimensions + t] = texture[i*dimensions + t];
            } else {
                result[i*stride + dimensions + t] = 0;
            }
        }
    }
    return result;
}

pub const triangle = Primitive{
    .type = .triangles,
    .array = &intersperseAttributes(
        // Position,
        2, &[_]f32{
            -0.5, -0.5,
            0.5, -0.5,
            0, 0.5,
        },
        // Texture (placeholder)
        &[_]f32{
            0.0, 0.0,
            0.0, 0.0,
            0.0, 0.0,
        }
    ),
    .indices = &[_]u32{
        0, 1, 2,
    },
};

pub const square = Primitive{
    .type = .triangle_strip,
    .array = &intersperseAttributes(
        // Position
        2, &[_]f32{
            -0.5, -0.5,
            0.5, -0.5,
            -0.5, 0.5,
            0.5, 0.5,
        },
        // Texture
        &[_]f32{
            0.0, 0.0,
            1.0, 0.0,
            0.0, 1.0,
            1.0, 1.0,
        }
    ),
    .indices = &[_]u32{
        0, 1, 2, 3,
    },
};

pub const square_lines = Primitive{
    .type = .line_loop,
    .array = &intersperseAttributes(
        // Position
        2, &[_]f32{
            -0.5, -0.5,
            0.5, -0.5,
            0.5, 0.5,
            -0.5, 0.5,
        },
        null
    ),
    .indices = &[_]u32{
        0, 1, 2, 3,
    },
};

pub const circle = Primitive{
    .type = .triangle_fan,
    .array = &intersperseAttributes(
        // Position
        2, circle: {
            const vertices = 60;
            var data: [vertices * 2]f32 = undefined;
            for (0..vertices) |i| {
                const radians = @as(comptime_float, i) / @as(comptime_float, vertices) * std.math.tau;
                data[i * 2] = std.math.cos(radians) * 0.5;
                data[i * 2 + 1] = std.math.sin(radians) * 0.5;
            }

            const const_data = data;
            break :circle &const_data;
        },
        null,
    ),
    .indices = circle_indices: {
        const vertices = 60;
        var data: [vertices + 1]u32 = undefined;
        for (0..vertices) |i| data[i] = i;
        data[vertices] = 0;

        const const_data = data;
        break :circle_indices &const_data;
    }
};

pub const arrow = Primitive{
    .type = .triangle_strip,
    .array = &intersperseAttributes(
        // Position
        2, &[_]f32{
            0.30, -0.50,
            0.46, -0.42,
            0.00,  0.10,
            0.00,  0.50,
            -0.30, -0.50,
            -0.46, -0.42,
        },
        null
    ),
    .indices = &[_]u32{
        0, 1, 2, 3, 4, 5,
    },
};

const selection_quadrant_start_factor = 4;
const selection_layer_vertices = selection_vertices: {
    // Ensure vertices divisible by required factors
    const factors =
        4   // quadrants
        * 2 // layers
        * selection_quadrant_start_factor;

    var layer_vertices = @max(64, factors * 2);
    layer_vertices = @divFloor(layer_vertices, factors) * factors;
    if (layer_vertices == 0) {
        @compileError("Selection vertices must be at least " ++ std.fmt.comptimePrint("{d}", .{factors}));
    }

    break :selection_vertices layer_vertices;
};

pub const selection = Primitive{
    .type = .triangles,
    .array = &intersperseAttributes(
        // Position
        2, selection: {
            const layer_quadrant_vertices = @divFloor(selection_layer_vertices, 4);

            const radians_quarter = std.math.tau / 4.0;
            const iarc = std.math.tau / @as(comptime_float, selection_layer_vertices);

            const inner_radius = 0x.9A;
            const outer_radius = 0x.A6;

            const quadrant_quads = layer_quadrant_vertices;
            const quadrant_start = @divFloor(quadrant_quads * (selection_quadrant_start_factor - 1), selection_quadrant_start_factor * 2);
            const quadrant_used_length = @divFloor(quadrant_quads, selection_quadrant_start_factor);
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
            break :selection &const_position;
        },
        null
            ),
        .indices = selection_indices: {
            const layer_quadrant_vertices = @divFloor(selection_layer_vertices, 4);
            const quadrant_quads = layer_quadrant_vertices;
            const quadrant_start = @divFloor(quadrant_quads * (selection_quadrant_start_factor - 1), selection_quadrant_start_factor * 2);
            const quadrant_used_length = @divFloor(quadrant_quads, selection_quadrant_start_factor);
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
            break :selection_indices &const_data;
        },
    };
