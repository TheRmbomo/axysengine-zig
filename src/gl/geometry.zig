const std = @import("std");
const gl = @import("gl");

const Primitive = @import("primitives.zig").Primitive;

pub const AABB = struct {
	dimensions: u8,
	data: []const f32,

	pub fn fromPrimitive(allocator: std.mem.Allocator, primitive: Primitive) !AABB {
		const dimensions = primitive.dimensions;
		const data = primitive.position;

		std.debug.assert(data.len > 0);
		std.debug.assert(data.len % dimensions == 0);

		const aabb = try allocator.alloc(f32, 2*dimensions);
        errdefer allocator.free(aabb);

		for (0..dimensions) |d| {
			aabb[d*2 + 0] = std.math.inf(f32);
			aabb[d*2 + 1] = -std.math.inf(f32);
		}

		for (0..data.len / dimensions) |i| for (0..dimensions) |d| {
			const v = data[i*dimensions + d];
			if (v < aabb[d*2 + 0]) aabb[d*2 + 0] = v;
			if (v > aabb[d*2 + 1]) aabb[d*2 + 1] = v;
		};

		return AABB{
			.dimensions = dimensions,
			.data = aabb,
		};
	}

	pub fn deinit(self: AABB, allocator: std.mem.Allocator) void {
		allocator.free(self.data);
	}
};

pub const Geometry = struct {
	buffer: gl.Buffer,
	vao: gl.VertexArray,
	vertices: usize,
	aabb: AABB,

	pub fn deinit(self: Geometry, allocator: std.mem.Allocator) void {
		self.aabb.deinit(allocator);
	}
};

pub fn createGeometry(allocator: std.mem.Allocator, primitive: Primitive) !Geometry {
	const buffer = gl.genBuffer();
	const vao = gl.createVertexArray();

	gl.bindBuffer(buffer, .array_buffer);
	gl.bufferData(.array_buffer, f32, primitive.position, primitive.usage);

	gl.bindVertexArray(vao);
	gl.enableVertexAttribArray(0);
	gl.vertexAttribPointer(0, primitive.dimensions, .float, false, 0, 0);

	return .{
		.buffer = buffer,
		.vao = vao,
		.vertices = primitive.position.len / primitive.dimensions,
		.aabb = try AABB.fromPrimitive(allocator, primitive),
	};
}
