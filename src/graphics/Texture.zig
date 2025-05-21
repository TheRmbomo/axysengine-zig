const std = @import("std");
const GlModule = @import("gl");

const graphics = @import("index.zig");

const Texture = @This();

gl: GlModule.Texture,
width: usize,
height: usize,

pub fn resolution(texture: Texture) graphics.Vec2 {
    return .{ .x = @floatFromInt(texture.width), .y = @floatFromInt(texture.height) };
}

pub fn aspect(texture: Texture) f32 {
    return @as(f32, @floatFromInt(texture.width))/@as(f32, @floatFromInt(texture.height));
}                                                                                         
