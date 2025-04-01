const std = @import("std");
const gl = @import("gl");

pub const Primitive = struct {
	dimensions: u8 = 2,
	type: gl.PrimitiveType,
	position: []const f32,
	usage: gl.BufferUsage = .static_draw,
};

pub const triangle = Primitive{
	.type = .triangles,
	.position = &[_]f32{
		-0.5, -0.5,
		0.5, -0.5,
		0, 0.5,
	},
};

pub const square = Primitive{
	.type = .triangle_strip,
	.position = &[_]f32{
		-0.5, -0.5,
		0.5, -0.5,
		-0.5, 0.5,
		0.5, 0.5,
	},
};

pub const rectangle = Primitive{
	.type = .line_loop,
	.position = &[_]f32{
		-0.5, -0.5,
		0.5, -0.5,
		0.5, 0.5,
		-0.5, 0.5,
	},
};

pub const circle = Primitive{
	.type = .triangle_fan,
	.position = circle: {
		const vertices = 60;
		var data: [vertices * 2 + 2]f32 = undefined;
		for (0..vertices) |i| {
			const radians = @as(comptime_float, i) / @as(comptime_float, vertices) * std.math.tau;
			data[i * 2] = std.math.cos(radians) * 0.5;
			data[i * 2 + 1] = std.math.sin(radians) * 0.5;
		}
		data[vertices * 2] = data[0];
		data[vertices * 2 + 1] = data[1];

		const const_data = data;
		break :circle &const_data;
	},
};

pub const arrow = Primitive{
    .type = .triangle_strip,
    .position = &[_]f32{
        0.30, -0.50,
        0.46, -0.42,
        0.00,  0.10,
        0.00,  0.50,
        -0.30, -0.50,
        -0.46, -0.42,
    },
};

pub const selection = Primitive{
    .type = .triangles,
    .position = selection: {
        const quadrant_start_factor = 4;

        // Ensure vertices divisible by required factors
		const factors =
            4   // quadrants
            * 2 // layers
            * quadrant_start_factor;

		var layer_vertices = @max(60, factors * 2);

        layer_vertices = @divFloor(layer_vertices, factors) * factors;
        if (layer_vertices == 0) {
            @compileError("Selection vertices must be at least " ++ std.fmt.comptimePrint("{d}", .{factors}));
        }

        const layer_quadrant_vertices = @divFloor(layer_vertices, 4);
        const iarc = std.math.tau / @as(comptime_float, layer_vertices);

        const inner_radius = 0x.9A;
        const outer_radius = 0x.A6;

        const quadrant_quads = layer_quadrant_vertices;
        const quadrant_start = @divFloor(quadrant_quads * (quadrant_start_factor - 1), quadrant_start_factor * 2);
        const quadrant_used_length = @divFloor(quadrant_quads, quadrant_start_factor);
        const quadrant_end = quadrant_start + quadrant_used_length;

		var position: [4 * quadrant_used_length * 12]f32 = undefined;

        for (0..4) |quadrant| {
            for (quadrant_start..quadrant_end) |i| {
                const i_f = @as(comptime_float, i);
                const quadrant_radians = @as(comptime_float, quadrant) * std.math.tau / 4.0;
                const radians = i_f * iarc + quadrant_radians;
                const next_radians = (i_f + 1.0) * iarc + quadrant_radians;

                const quadrant_i = quadrant * quadrant_used_length * 12;
                const quad_i = (i - quadrant_start) * 12;

                position[quadrant_i + quad_i + 0] = std.math.cos(radians) * inner_radius;
                position[quadrant_i + quad_i + 1] = std.math.sin(radians) * inner_radius;

                var x = std.math.cos(radians) * outer_radius;
                var y = std.math.sin(radians) * outer_radius;
                position[quadrant_i + quad_i + 2] = x;
                position[quadrant_i + quad_i + 3] = y;
                position[quadrant_i + quad_i + 8] = x;
                position[quadrant_i + quad_i + 9] = y;

                x = std.math.cos(next_radians) * inner_radius;
                y = std.math.sin(next_radians) * inner_radius;
                position[quadrant_i + quad_i + 4] = x;
                position[quadrant_i + quad_i + 5] = y;
                position[quadrant_i + quad_i + 6] = x;
                position[quadrant_i + quad_i + 7] = y;

                position[quadrant_i + quad_i + 10] = std.math.cos(next_radians) * outer_radius;
                position[quadrant_i + quad_i + 11] = std.math.sin(next_radians) * outer_radius;
            }
        }

		const const_position = position;
        break :selection &const_position;
    },
};
