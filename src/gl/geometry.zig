const std = @import("std");
const gl = @import("gl");

const Primitive = @import("primitives/index.zig").Primitive;

pub const AABB = struct {
    dimensions: u8,
    data: []const f32,

    pub fn fromPrimitive(allocator: std.mem.Allocator, primitive: Primitive) !AABB {
        const dimensions = primitive.dimensions;
        const stride = dimensions + 2;

        const aabb = try allocator.alloc(f32, 2*dimensions);
        errdefer allocator.free(aabb);

        for (0..dimensions) |d| {
            aabb[d*2 + 0] = std.math.inf(f32);
            aabb[d*2 + 1] = -std.math.inf(f32);
        }

        for (0..primitive.array.len / stride) |i| for (0..dimensions) |d| {
            const v = primitive.array[i*stride + d];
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
    vao: gl.VertexArray,
    vbo: gl.Buffer,
    ebo: gl.Buffer,
    indices: usize,
    aabb: AABB,
    primitive_type: gl.PrimitiveType,

    pub fn deinit(self: Geometry, allocator: std.mem.Allocator) void {
        gl.deleteVertexArray(self.vao);
        gl.deleteBuffer(self.vbo);
        gl.deleteBuffer(self.ebo);
        self.aabb.deinit(allocator);
    }

    pub fn draw(geometry: Geometry) void {
        gl.bindVertexArray(geometry.vao);
        gl.drawElements(geometry.primitive_type, geometry.indices, .unsigned_int, 0);
    }
};

pub fn createGeometry(allocator: std.mem.Allocator, primitive: Primitive) !Geometry {
    const vao = gl.createVertexArray();
    const vbo = gl.genBuffer();
    const ebo = gl.genBuffer();

    gl.bindVertexArray(vao);

    gl.bindBuffer(vbo, .array_buffer);
    gl.bufferData(.array_buffer, f32, primitive.array, primitive.usage);

    gl.bindBuffer(ebo, .element_array_buffer);
    gl.bufferData(.element_array_buffer, u32, primitive.indices, primitive.usage);

    gl.enableVertexAttribArray(0);
    gl.vertexAttribPointer(0, primitive.dimensions, .float, false, (primitive.dimensions + 2) * @sizeOf(f32), 0);

    gl.enableVertexAttribArray(1);
    gl.vertexAttribPointer(1, 2, .float, false, (primitive.dimensions + 2) * @sizeOf(f32), primitive.dimensions * @sizeOf(f32));

    return .{
        .vao = vao,
        .vbo = vbo,
        .ebo = ebo,
        .indices = primitive.indices.len,
        .aabb = try AABB.fromPrimitive(allocator, primitive),
        .primitive_type = primitive.type,
    };
}
