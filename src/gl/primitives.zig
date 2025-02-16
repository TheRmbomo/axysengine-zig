const std = @import("std");
const gl = @import("gl");

pub const Primitive = struct {
	dimensions: u8,
	type: gl.PrimitiveType,
	data: []const f32,
	usage: gl.BufferUsage,
};

pub const triangle = Primitive{
	.dimensions = 2,
	.type = .triangles,
	.data = &[_]f32{
		-0.5, -0.5,
		0.5, -0.5,
		0, 0.5,
	},
	.usage = .static_draw,
};

pub const square = Primitive{
	.dimensions = 2,
	.type = .triangle_strip,
	.data = &[_]f32{
		-0.5, -0.5,
		0.5, -0.5,
		-0.5, 0.5,
		0.5, 0.5,
	},
	.usage = .static_draw,
};

pub const rectangle = Primitive{
	.dimensions = 2,
	.type = .line_loop,
	.data = &[_]f32{
		-0.5, -0.5,
		0.5, -0.5,
		0.5, 0.5,
		-0.5, 0.5,
	},
	.usage = .static_draw,
};

pub const circle = Primitive{
	.dimensions = 2,
	.type = .triangle_fan,
	.data = circle: {
		const vertices = 60;
		var data: [2 + vertices * 2 + 2]f32 = undefined;
		data[0] = 0;
		data[1] = 0;
		for (0..vertices) |i| {
			const radians = @as(comptime_float, i) / @as(comptime_float, vertices) * std.math.tau;
			data[2 + i * 2] = std.math.cos(radians) * 0.5;
			data[2 + i * 2 + 1] = std.math.sin(radians) * 0.5;
		}
		data[2 + vertices * 2] = data[2];
		data[2 + vertices * 2 + 1] = data[3];

		const const_data = data;
		break :circle &const_data;
	},
	.usage = .static_draw,
};
