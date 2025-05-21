const std = @import("std");
const gl = @import("gl");
const sdl = @import("sdl2");

const Font = @import("Font.zig");
const Texture = @import("Texture.zig");

const Text = @This();

surface: sdl.Surface,
texture: Texture,

pub fn create(font: Font, text: [:0]const u8, color: sdl.Color, width: u31, height: u31) !?Text {
    const surface = try createSurface(font, text, color, width, height) orelse return null;
    const s = surface.ptr;

    const gl_texture = gl.genTexture();
    gl.bindTexture(gl_texture, .@"2d");
    gl.binding.texParameteri(gl.binding.TEXTURE_2D, gl.binding.TEXTURE_WRAP_S, gl.binding.CLAMP_TO_EDGE);
    gl.binding.texParameteri(gl.binding.TEXTURE_2D, gl.binding.TEXTURE_WRAP_T, gl.binding.CLAMP_TO_EDGE);
    gl.binding.texParameteri(gl.binding.TEXTURE_2D, gl.binding.TEXTURE_MIN_FILTER, gl.binding.NEAREST);
    gl.binding.texParameteri(gl.binding.TEXTURE_2D, gl.binding.TEXTURE_MAG_FILTER, gl.binding.NEAREST);
    gl.pixelStore(.unpack_row_length, @intCast(@divFloor(s.pitch, 4)));

    const texture: Texture = .{ .gl = gl_texture, .width = @intCast(s.w), .height = @intCast(s.h) };
    gl.textureImage2D(.@"2d", 0, .rgba, texture.width, texture.height, .bgra, .unsigned_byte, @ptrCast(s.pixels));

    return .{
        .surface = surface,
        .texture = texture,
    };
}

pub fn modify(font: Font, text: [:0]const u8, color: sdl.Color, width: u31, height: u31, texture: *Texture) !?Text {
    const surface = try createSurface(font, text, color, width, height) orelse return null;
    const s = surface.ptr;

    gl.bindTexture(texture.gl, .@"2d");
    gl.pixelStore(.unpack_row_length, @intCast(@divFloor(s.pitch, 4)));

    texture.width = @intCast(s.w);
    texture.height = @intCast(s.h);
    gl.textureImage2D(.@"2d", 0, .rgba, texture.width, texture.height, .bgra, .unsigned_byte, @ptrCast(s.pixels));

    return .{
        .surface = surface,
        .texture = texture.*,
    };
}

fn createSurface(
    font: Font, text: [:0]const u8, color: sdl.Color, width: u31, height: u31,
) !?sdl.Surface {
    if (text.len == 0) return null;

    const desired_size: f32 = 24;
    const size_ratio: f32 = desired_size / @as(f32, @floatFromInt(font.size));
    const i_size_ratio: f32 = 1.0 / size_ratio;

    const string_surface = try font.sdl.renderTextBlendedWrapped(text, color, @intFromFloat(@as(f32, @floatFromInt(width)) * i_size_ratio));
    defer string_surface.destroy();

    // const font_height = font.ascent - font.descent;

    const result_surface = try sdl.createRgbSurfaceWithFormat(width, height, .argb8888);

    var rect = sdl.Rectangle{
        // Currently disabled during testing
        // 5 : preference as extra margin to avoid negative numbers / cut off text
        // .y = font_height - string_surface.ptr.h + 5,

        .width = @intFromFloat(@as(f32, @floatFromInt(string_surface.ptr.w)) * size_ratio),
        .height = @intFromFloat(@as(f32, @floatFromInt(string_surface.ptr.h)) * size_ratio),
    };

    try sdl.blitScaled(string_surface, null, result_surface, &rect);

    return result_surface;
}
