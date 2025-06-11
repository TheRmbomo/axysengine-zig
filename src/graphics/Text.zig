const std = @import("std");
const Allocator = std.mem.Allocator;
const gl = @import("gl");
const sdl = @import("sdl2");

const Font = @import("Font.zig");
const Texture = @import("Texture.zig");

const Text = @This();

surface: sdl.Surface,
texture: Texture,

pub fn create(
    allocator: Allocator,
    font: Font,
    font_size: f32,
    lines: [][:0]const u8,
    color: sdl.Color,
    width: u31,
    height: u31,
    maybe_texture: ?*Texture,
) !?Text {
    const surface = try createSurface(allocator, font, font_size, lines, color, width, height) orelse return null;
    const s = surface.ptr;

    const texture: Texture = if (maybe_texture) |texture| modify_texture: {
        gl.bindTexture(texture.gl, .@"2d");
        gl.pixelStore(.unpack_row_length, @intCast(@divFloor(s.pitch, 4)));

        texture.width = @intCast(s.w);
        texture.height = @intCast(s.h);
        gl.textureImage2D(.@"2d", 0, .rgba, texture.width, texture.height, .bgra, .unsigned_byte, @ptrCast(s.pixels));

        break :modify_texture texture.*;
    } else create_texture: {
        const gl_texture = gl.genTexture();
        gl.bindTexture(gl_texture, .@"2d");
        gl.binding.texParameteri(gl.binding.TEXTURE_2D, gl.binding.TEXTURE_WRAP_S, gl.binding.CLAMP_TO_EDGE);
        gl.binding.texParameteri(gl.binding.TEXTURE_2D, gl.binding.TEXTURE_WRAP_T, gl.binding.CLAMP_TO_EDGE);
        gl.binding.texParameteri(gl.binding.TEXTURE_2D, gl.binding.TEXTURE_MIN_FILTER, gl.binding.NEAREST);
        gl.binding.texParameteri(gl.binding.TEXTURE_2D, gl.binding.TEXTURE_MAG_FILTER, gl.binding.NEAREST);
        gl.pixelStore(.unpack_row_length, @intCast(@divFloor(s.pitch, 4)));

        const texture: Texture = .{
            .gl = gl_texture,
            .width = @intCast(s.w),
            .height = @intCast(s.h),
        };
        gl.textureImage2D(.@"2d", 0, .rgba, texture.width, texture.height, .bgra, .unsigned_byte, @ptrCast(s.pixels));

        break :create_texture texture;
    };

    return .{ .surface = surface, .texture = texture };
}

fn createSurface(
    allocator: Allocator,
    font: Font,
    font_size: f32,
    lines: [][:0]const u8,
    color: sdl.Color,
    width: u31,
    height: u31,
) !?sdl.Surface {
    if (lines.len == 0) return null;

    const result_surface = try sdl.createRgbSurfaceWithFormat(width, height, .argb8888);

    const size_ratio: f32 = font_size / font.size;

    for (0.., lines) |i, line| {
        _ = allocator;

        std.debug.print("line \"{s}\"\n", .{line});

        const string_surface = try font.sdl.renderTextBlended(
            line, color,
            // @intFromFloat(@as(f32, @floatFromInt(width)) / size_ratio)
        );
        defer string_surface.destroy();

        // const font_height = font.ascent - font.descent;

        var rect = sdl.Rectangle{
            // Currently disabled during testing
            // 5 : preference as extra margin to avoid negative numbers / cut off text
            // .y = font_height - string_surface.ptr.h + 5,
    
            .y = @intFromFloat(@as(f32, @floatFromInt(@as(c_int, @intCast(i)) * (font.ascent - font.descent + font.line_skip))) * size_ratio),

            .width = @intFromFloat(@as(f32, @floatFromInt(string_surface.ptr.w)) * size_ratio),
            .height = @intFromFloat(@as(f32, @floatFromInt(string_surface.ptr.h)) * size_ratio),
        };

        try sdl.blitScaled(string_surface, null, result_surface, &rect);
    }

    return result_surface;
}
