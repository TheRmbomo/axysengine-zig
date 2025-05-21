const std = @import("std");
const gl = @import("gl");

const graphics = @import("index.zig");

x: f32,
y: f32,
z: f32,
w: f32,

pub const zero = @This(){ .x = 0, .y = 0, .z = 0, .w = 0 };
pub const one = @This(){ .x = 1, .y = 1, .z = 1, .w = 1 };

pub const _x = @This(){ .x = 1, .y = 0, .z = 0, .w = 0 };
pub const _y = @This(){ .x = 0, .y = 1, .z = 0, .w = 0 };
pub const _z = @This(){ .x = 0, .y = 0, .z = 1, .w = 0 };
pub const _w = @This(){ .x = 0, .y = 0, .z = 0, .w = 1 };

pub const white = one;
pub const black = _w;

pub const red = @This(){ .x = 1, .y = 0, .z = 0, .w = 1 };
pub const green = @This(){ .x = 0, .y = 1, .z = 0, .w = 1 };
pub const blue = @This(){ .x = 0, .y = 0, .z = 1, .w = 1 };

pub const cyan = @This(){ .x = 0, .y = 1, .z = 1, .w = 1 };
pub const yellow = @This(){ .x = 1, .y = 1, .z = 0, .w = 1 };
pub const magenta = @This(){ .x = 1, .y = 0, .z = 1, .w = 1 };

pub inline fn toArray(v: @This()) [4]f32 { return .{ v.x, v.y, v.z, v.w }; }

pub fn vec2(v: @This()) graphics.Vec2 { return .{ .x = v.x, .y = v.y }; }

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

pub fn load(v: @This(), location: ?u32) void { gl.uniform4f(location, v.x, v.y, v.z, v.w); }

pub fn format(
    self: @This(),
    comptime _: []const u8,
    _: std.fmt.FormatOptions,
    writer: anytype,
) !void {
    _ = try writer.print("Vec4{{{d:.2}, {d:.2}, {d:.2}, {d:.2}}}", .{self.x, self.y, self.z, self.w});
}
