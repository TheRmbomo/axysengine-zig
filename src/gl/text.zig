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

    const texture = gl.genTexture();
    gl.bindTexture(texture, .@"2d");
    gl.binding.texParameteri(gl.binding.TEXTURE_2D, gl.binding.TEXTURE_WRAP_S, gl.binding.CLAMP_TO_EDGE);
    gl.binding.texParameteri(gl.binding.TEXTURE_2D, gl.binding.TEXTURE_WRAP_T, gl.binding.CLAMP_TO_EDGE);
    gl.binding.texParameteri(gl.binding.TEXTURE_2D, gl.binding.TEXTURE_MIN_FILTER, gl.binding.NEAREST);
    gl.binding.texParameteri(gl.binding.TEXTURE_2D, gl.binding.TEXTURE_MAG_FILTER, gl.binding.NEAREST);
    gl.pixelStore(.unpack_row_length, @intCast(@divFloor(surface.ptr.pitch, 4)));
    gl.textureImage2D(.@"2d", 0, .rgba, @intCast(surface.ptr.w), @intCast(surface.ptr.h), .bgra, .unsigned_byte, @ptrCast(surface.ptr.pixels));

    const aspect = @as(f32, @floatFromInt(surface.ptr.w))/@as(f32, @floatFromInt(surface.ptr.h));

    // inscribing a rectangle into a circle: 2*R/@sqrt(A*A + 1)
    // const text_factor = (2*0.5)/@sqrt(text_aspect*text_aspect + 1);

    return .{
        .surface = surface,
        .texture = texture,
        .aspect = aspect,
    };
}
