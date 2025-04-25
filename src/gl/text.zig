const std = @import("std");
const gl = @import("gl");

const sdl = @import("sdl2");

pub const Text = struct{
    surface: sdl.Surface,
    texture: gl.Texture,
    aspect: f32,
};

pub fn createText(font: sdl.ttf.Font, text: [:0]const u8, color: sdl.Color) !Text {
    const surface = try font.renderTextBlended(text, color);
    const s = surface.ptr;

    const texture = gl.genTexture();
    gl.bindTexture(texture, .@"2d");
    gl.binding.texParameteri(gl.binding.TEXTURE_2D, gl.binding.TEXTURE_WRAP_S, gl.binding.CLAMP_TO_EDGE);
    gl.binding.texParameteri(gl.binding.TEXTURE_2D, gl.binding.TEXTURE_WRAP_T, gl.binding.CLAMP_TO_EDGE);
    gl.binding.texParameteri(gl.binding.TEXTURE_2D, gl.binding.TEXTURE_MIN_FILTER, gl.binding.NEAREST);
    gl.binding.texParameteri(gl.binding.TEXTURE_2D, gl.binding.TEXTURE_MAG_FILTER, gl.binding.NEAREST);
    gl.pixelStore(.unpack_row_length, @intCast(@divFloor(s.pitch, 4)));
    gl.textureImage2D(.@"2d", 0, .rgba, @intCast(s.w), @intCast(s.h), .bgra, .unsigned_byte, @ptrCast(s.pixels));

    return .{
        .surface = surface,
        .texture = texture,
        .aspect = @as(f32, @floatFromInt(s.w))/@as(f32, @floatFromInt(s.h)),
    };
}

pub fn modifyText(font: sdl.ttf.Font, text: [:0]const u8, color: sdl.Color, texture: gl.Texture) !?Text {
    if (text.len == 0) return null;

    const new_surface = try font.renderTextBlended(text, color);
    const s = new_surface.ptr;

    gl.bindTexture(texture, .@"2d");
    gl.pixelStore(.unpack_row_length, @intCast(@divFloor(s.pitch, 4)));
    gl.textureImage2D(.@"2d", 0, .rgba, @intCast(s.w), @intCast(s.h), .bgra, .unsigned_byte, @ptrCast(s.pixels));

    return .{
        .surface = new_surface,
        .texture = texture,
        .aspect = @as(f32, @floatFromInt(s.w))/@as(f32, @floatFromInt(s.h)),
    };
}
