const std = @import("std");
const gl = @import("gl");

const sdl = @import("sdl2");

extern fn TTF_FontAscent(font: *const sdl.c.TTF_Font) c_int;
extern fn TTF_FontDescent(font: *const sdl.c.TTF_Font) c_int;
extern fn TTF_FontLineSkip(font: *const sdl.c.TTF_Font) c_int;

pub const Font = struct{
    sdl: sdl.ttf.Font,
    size: usize,
    ascent: c_int,
    descent: c_int,
    line_skip: c_int,

    pub fn open(comptime file: [:0]const u8, size: usize) !Font {
        const sdl_font = try sdl.ttf.openFont(file, @intCast(size));
        return .{
            .sdl = sdl_font,
            .size = size,
            .ascent = TTF_FontAscent(sdl_font.ptr),
            .descent = TTF_FontDescent(sdl_font.ptr),
            .line_skip = TTF_FontLineSkip(sdl_font.ptr),
        };
    }
};

pub const Text = struct{
    surface: sdl.Surface,
    texture: gl.Texture,
    aspect: f32,
};

pub fn createTextSurface(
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

    // const aspect = @as(f32, @floatFromInt(string_surface.ptr.h)) / @as(f32, @floatFromInt(string_surface.ptr.w));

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

pub fn createText(font: Font, text: [:0]const u8, color: sdl.Color, width: u31, height: u31) !?Text {
    const surface = try createTextSurface(font, text, color, width, height) orelse return null;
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

pub fn modifyText(font: Font, text: [:0]const u8, color: sdl.Color, width: u31, height: u31, texture: gl.Texture) !?Text {
    const surface = try createTextSurface(font, text, color, width, height) orelse return null;
    const s = surface.ptr;

    gl.bindTexture(texture, .@"2d");
    gl.pixelStore(.unpack_row_length, @intCast(@divFloor(s.pitch, 4)));
    gl.textureImage2D(.@"2d", 0, .rgba, @intCast(s.w), @intCast(s.h), .bgra, .unsigned_byte, @ptrCast(s.pixels));

    return .{
        .surface = surface,
        .texture = texture,
        .aspect = @as(f32, @floatFromInt(s.w))/@as(f32, @floatFromInt(s.h)),
    };
}
