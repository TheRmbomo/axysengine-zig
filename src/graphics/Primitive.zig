const std = @import("std");
const gl = @import("gl");

pub const circle_selection = @import("primitives/circle_selection.zig").circle_selection;
pub const square_selection = @import("primitives/square_selection.zig").square_selection;

const Primitive = @This();

dimensions: u8 = 2,
type: gl.PrimitiveType,
array: []const f32,
indices: []const u32,
usage: gl.BufferUsage = .static_draw,

pub fn stride(dimensions: u8) u8 { return dimensions + 2; }

pub fn intersperseAttributes(
    dimensions: u8,
    position: []const f32,
    maybe_texture: ?[]const f32,
) [position.len + position.len / dimensions * 2]f32 {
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

    const s = stride(dimensions);

    var result: [items*s]f32 = undefined;
    for (0..items) |i| {
        for (0..dimensions) |d| {
            result[i*s + d] = position[i*dimensions + d];
        }

        for (0..2) |t| {
            if (maybe_texture) |texture| {
                result[i*s + dimensions + t] = texture[i*dimensions + t];
            } else {
                result[i*s + dimensions + t] = 0;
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
