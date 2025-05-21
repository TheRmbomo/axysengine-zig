const std = @import("std");
const gl = @import("gl");

const Primitive = @import("Primitive.zig");

const Geometry = @This();

vao: gl.VertexArray,
vbo: gl.Buffer,
ebo: gl.Buffer,
indices: usize = 0,
draw_type: gl.PrimitiveType = .triangles,

pub fn destroy(self: Geometry) void {
    gl.deleteVertexArray(self.vao);
    gl.deleteBuffer(self.vbo);
    gl.deleteBuffer(self.ebo);
}

pub fn draw(geometry: Geometry) void {
    gl.bindVertexArray(geometry.vao);
    gl.drawElements(geometry.draw_type, geometry.indices, .unsigned_int, 0);
}

pub fn create() !Geometry { return .{
    .vao = gl.createVertexArray(),
    .vbo = gl.genBuffer(),
    .ebo = gl.genBuffer(),
}; }

pub fn loadPrimitive(geometry: *Geometry, primitive: Primitive) !void {
    gl.bindVertexArray(geometry.vao);

    gl.bindBuffer(geometry.vbo, .array_buffer);
    gl.bufferData(.array_buffer, f32, primitive.array, primitive.usage);

    gl.bindBuffer(geometry.ebo, .element_array_buffer);
    gl.bufferData(.element_array_buffer, u32, primitive.indices, primitive.usage);

    gl.enableVertexAttribArray(0);
    gl.vertexAttribPointer(0, primitive.dimensions, .float, false, (primitive.dimensions + 2) * @sizeOf(f32), 0);

    gl.enableVertexAttribArray(1);
    gl.vertexAttribPointer(1, 2, .float, false, (primitive.dimensions + 2) * @sizeOf(f32), primitive.dimensions * @sizeOf(f32));

    geometry.indices = primitive.indices.len;
    geometry.draw_type = primitive.type;
}
