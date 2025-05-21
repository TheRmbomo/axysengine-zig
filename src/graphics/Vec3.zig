const std = @import("std");
const gl = @import("gl");

const graphics = @import("index.zig");

x: f32,
y: f32,
z: f32,

pub const zero = @This(){ .x = 0, .y = 0, .z = 0 };
pub const one = @This(){ .x = 1, .y = 1, .z = 1 };

pub const _x = @This(){ .x = 1, .y = 0, .z = 0 };
pub const _y = @This(){ .x = 0, .y = 1, .z = 0 };
pub const _z = @This(){ .x = 0, .y = 0, .z = 1 };

pub const white = one;
pub const red = _x;
pub const green = _y;
pub const blue = _z;
pub const cyan = @This(){ .x = 0, .y = 1, .z = 1 };
pub const yellow = @This(){ .x = 1, .y = 1, .z = 0 };
pub const magenta = @This(){ .x = 1, .y = 0, .z = 1 };

pub inline fn toArray(v: @This()) [3]f32 { return .{ v.x, v.y, v.z }; }

pub fn vec2(self: @This()) graphics.Vec2 {
    return graphics.Vec2{ .x = self.x, .y = self.y };
}

pub fn vec4(self: @This(), w: f32) graphics.Vec4 {
    return graphics.Vec4{ .x = self.x, .y = self.y, .z = self.z, .w = w };
}

pub fn mat4Translate(self: @This()) graphics.Mat4 {
    return graphics.Mat4.translate(self.x, self.y, self.z);
}

pub fn mat4Scale(self: @This()) graphics.Mat4 {
    return graphics.Mat4.scale(self.x, self.y, self.z);
}

pub fn load(v: @This(), location: ?u32) void { gl.uniform3f(location, v.x, v.y, v.z); }

pub fn format(
    self: @This(),
    comptime _: []const u8,
    _: std.fmt.FormatOptions,
    writer: anytype,
) !void {
    _ = try writer.print("Vec3{{{d:.2}, {d:.2}, {d:.2}}}", .{self.x, self.y, self.z});
}
