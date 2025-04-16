const std = @import("std");
const Mat4 = @import("mat.zig").Mat4;

pub const Vec2 = struct {
    x: f32,
    y: f32,

    pub const zero = Vec2{ .x = 0, .y = 0 };
    pub const one = Vec2{ .x = 1, .y = 1 };

    pub const _x = Vec2{ .x = 1, .y = 0 };
    pub const _y = Vec2{ .x = 0, .y = 1 };

    pub inline fn toArray(v: @This()) [2]f32 { return .{ v.x, v.y }; }

    pub fn vec3(self: @This(), z: f32) Vec3 {
        return Vec3{ .x = self.x, .y = self.y, .z = z };
    }

    pub fn vec4(self: @This(), z: f32, w: f32) Vec4 {
        return Vec4{ .x = self.x, .y = self.y, .z = z, .w = w };
    }

    pub fn mat4Translate(self: @This(), z: f32) Mat4 {
        return Mat4.translate(self.x, self.y, z);
    }

    pub fn mat4Scale(self: @This(), z: f32) Mat4 {
        return Mat4.scale(self.x, self.y, z);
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

    pub fn format(
        self: @This(),
        comptime _: []const u8,
        _: std.fmt.FormatOptions,
        writer: anytype,
    ) !void {
        _ = try writer.print("Vec2{{{d:.2}, {d:.2}}}", .{self.x, self.y});
    }
};

pub const Vec3 = struct {
    x: f32,
    y: f32,
    z: f32,

    pub const zero = Vec3{ .x = 0, .y = 0, .z = 0 };
    pub const one = Vec3{ .x = 1, .y = 1, .z = 1 };

    pub const _x = Vec3{ .x = 1, .y = 0, .z = 0 };
    pub const _y = Vec3{ .x = 0, .y = 1, .z = 0 };
    pub const _z = Vec3{ .x = 0, .y = 0, .z = 1 };

    pub const white = one;
    pub const red = _x;
    pub const green = _y;
    pub const blue = _z;
    pub const cyan = Vec3{ .x = 0, .y = 1, .z = 1 };
    pub const yellow = Vec3{ .x = 1, .y = 1, .z = 0 };
    pub const magenta = Vec3{ .x = 1, .y = 0, .z = 1 };

    pub inline fn toArray(v: @This()) [3]f32 { return .{ v.x, v.y, v.z }; }

    pub fn vec2(self: @This()) Vec2 {
        return Vec2{ .x = self.x, .y = self.y };
    }

    pub fn vec4(self: @This(), w: f32) Vec4 {
        return Vec4{ .x = self.x, .y = self.y, .z = self.z, .w = w };
    }

    pub fn mat4Translate(self: @This()) Mat4 {
        return Mat4.translate(self.x, self.y, self.z);
    }

    pub fn mat4Scale(self: @This()) Mat4 {
        return Mat4.scale(self.x, self.y, self.z);
    }
};

pub const Vec4 = struct {
    x: f32,
    y: f32,
    z: f32,
    w: f32,

    pub const zero = Vec4{ .x = 0, .y = 0, .z = 0, .w = 0 };
    pub const _x = Vec4{ .x = 1, .y = 0, .z = 0, .w = 0 };
    pub const _y = Vec4{ .x = 0, .y = 1, .z = 0, .w = 0 };
    pub const _z = Vec4{ .x = 0, .y = 1, .z = 1, .w = 0 };
    pub const _w = Vec4{ .x = 0, .y = 1, .z = 0, .w = 1 };

    pub inline fn toArray(v: @This()) [4]f32 { return .{ v.x, v.y, v.z, v.w }; }

    pub fn vec2(v: @This()) Vec2 { return .{ .x = v.x, .y = v.y }; }

    pub fn len2(self: @This()) f32 {
        return self.x*self.x + self.y*self.y + self.z*self.z + self.w*self.w;
    }

    pub fn addWith(self: *@This(), b: *const @This()) void {
        self.x += b.x;
        self.y += b.y;
        self.z += b.z;
        self.w += b.w;
    }

    pub fn subWith(self: *@This(), b: *const @This()) void {
        self.x -= b.x;
        self.y -= b.y;
        self.z -= b.z;
        self.w -= b.w;
    }

    pub inline fn field(i: usize) [:0]const u8 { return switch(i) {
        0 => std.meta.fieldInfo(@This(), .x).name,
        1 => std.meta.fieldInfo(@This(), .y).name,
        2 => std.meta.fieldInfo(@This(), .z).name,
        3 => std.meta.fieldInfo(@This(), .w).name,
        else => unreachable,
    }; }

    pub fn format(
        self: @This(),
        comptime _: []const u8,
        _: std.fmt.FormatOptions,
        writer: anytype,
    ) !void {
        _ = try writer.print("Vec4{{{d:.2}, {d:.2}, {d:.2}, {d:.2}}}", .{self.x, self.y, self.z, self.w});
    }
};
