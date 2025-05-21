const std = @import("std");
const gl = @import("gl");

const SdlModule = @import("sdl2");

extern fn TTF_FontAscent(font: *const SdlModule.c.TTF_Font) c_int;
extern fn TTF_FontDescent(font: *const SdlModule.c.TTF_Font) c_int;
extern fn TTF_FontLineSkip(font: *const SdlModule.c.TTF_Font) c_int;

sdl: SdlModule.ttf.Font,
size: usize,
ascent: c_int,
descent: c_int,
line_skip: c_int,

pub fn open(comptime file: [:0]const u8, size: usize) !@This() {
    const sdl_font = try SdlModule.ttf.openFont(file, @intCast(size));
    return .{
        .sdl = sdl_font,
        .size = size,
        .ascent = TTF_FontAscent(sdl_font.ptr),
        .descent = TTF_FontDescent(sdl_font.ptr),
        .line_skip = TTF_FontLineSkip(sdl_font.ptr),
    };
}
