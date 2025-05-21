const std = @import("std");
const gl = @import("gl");

const graphics = @import("index.zig");

x: f32,
y: f32,

pub const zero = @This(){ .x = 0, .y = 0 };
pub const one = @This(){ .x = 1, .y = 1 };

pub const _x = @This(){ .x = 1, .y = 0 };
pub const _y = @This(){ .x = 0, .y = 1 };

pub inline fn toArray(v: @This()) [2]f32 { return .{ v.x, v.y }; }

pub fn vec3(self: @This(), z: f32) graphics.Vec3 {
    return graphics.Vec3{ .x = self.x, .y = self.y, .z = z };
}

pub fn vec4(self: @This(), z: f32, w: f32) graphics.Vec4 {
    return graphics.Vec4{ .x = self.x, .y = self.y, .z = z, .w = w };
}

pub fn mat4Translate(self: @This(), z: f32) graphics.Mat4 {
    return graphics.Mat4.translate(self.x, self.y, z);
}

pub fn mat4Scale(self: @This(), z: f32) graphics.Mat4 {
    return graphics.Mat4.scale(self.x, self.y, z);
}

pub fn len(self: @This()) f32 {
    return std.math.sqrt(self.len2());
}

pub fn len2(self: @This()) f32 {
    return self.x*self.x + self.y*self.y;
}

pub fn normalized(self: *const @This()) @This() {
    return self.mulScalar(1/self.len());
}

pub fn normalize(self: *const @This()) void {
    self.mulWithScalar(1/self.len());
}

pub fn negative(self: *const @This()) @This() {
    return .{ .x = -self.x, .y = -self.y };
}

pub fn negate(self: *@This()) void {
    self.x = -self.x;
    self.y = -self.y;
}

pub fn inverse(self: *const @This())  @This() {
    return .{ .x = 1/self.x, .y = 1/self.y };
}

pub fn invert(self: *@This()) void {
    self.x = 1/self.x;
    self.y = 1/self.y;
}

pub fn addScalar(self: *const @This(), c: f32) @This() {
    return .{ .x = self.x + c, .y = self.y + c };
}

pub fn addWithScalar(self: *@This(), c: f32) void {
    self.x += c;
    self.y += c;
}

pub fn add(a: *const @This(), b: *const @This()) @This() {
    return .{ .x = a.x + b.x, .y = a.y + b.y };
}

pub fn addWith(a: *@This(), b: *const @This()) void {
    a.x += b.x;
    a.y += b.y;
}

pub fn sub(a: *const @This(), b: *const @This()) @This() {
    return .{ .x = a.x - b.x, .y = a.y - b.y };
}

pub fn subWith(a: *@This(), b: *const @This()) void {
    a.x -= b.x;
    a.y -= b.y;
}

pub fn mulScalar(self: *const @This(), c: f32) @This() {
    return .{ .x = self.x * c, .y = self.y * c };
}

pub fn mulWithScalar(a: *@This(), c: f32) void {
    a.x *= c;
    a.y *= c;
}

pub fn lerp(a: *const @This(), b: *const @This(), t: f32) @This() {
    return .{
        .x = a.x + (b.x - a.x) * t,
        .y = a.y + (b.y - a.y) * t,
    };
}

pub fn lerpOf(self: *@This(), a: *const @This(), b: *const @This(), t: f32) void {
    self.x = a.x + (b.x - a.x) * t;
    self.y = a.y + (b.y - a.y) * t;
}

pub fn load(v: @This(), location: ?u32) void { gl.uniform2f(location, v.x, v.y); }

pub fn format(
    self: @This(),
    comptime _: []const u8,
    _: std.fmt.FormatOptions,
    writer: anytype,
) !void {
    _ = try writer.print("Vec2{{{d:.2}, {d:.2}}}", .{self.x, self.y});
}
