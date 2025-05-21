const std = @import("std");
const sdl = @import("sdl2");
const gl = @import("gl");

const Window = @import("app/index.zig").Window;

pub fn initWindow(width: usize, height: usize) !Window {
    // Set before creating window
    _ = sdl.c.SDL_GL_SetAttribute(sdl.c.SDL_GL_MULTISAMPLEBUFFERS, 1);
    _ = sdl.c.SDL_GL_SetAttribute(sdl.c.SDL_GL_MULTISAMPLESAMPLES, 8);

    const sdl_window = try sdl.createWindow(
        "AxysEngine",
        .{ .centered = {} }, .{ .centered = {} },
        width, height,
        .{ .context = .opengl, .vis = .shown },
    );

    const context = sdl.c.SDL_GL_CreateContext(sdl_window.ptr);

    // Uses current context
    _ = sdl.c.SDL_GL_SetSwapInterval(@as(c_int, 0));

    try gl.loadExtensions(void, getProcAddress);
    gl.clearColor(0x.1, 0x.1, 0x.1, 0x1);

    gl.enable(.blend);
    gl.blendFunc(.src_alpha, .one_minus_src_alpha);
    gl.blendEquation(.add);

    gl.enable(.depth_test);
    gl.depthFunc(.less);

    gl.enable(.multisample);

    // gl.enable(.cull_face);
    // gl.frontFace(.ccw);
    // gl.cullFace(.back);

    // gl.polygonMode(.front_and_back, .line);
    // gl.lineWidth(2);

    return Window{ .width = width, .height = height, .sdl = sdl_window, .context = context };  
}

fn getProcAddress(comptime _: type, symbolName: [:0]const u8) ?*const anyopaque {
    return sdl.c.SDL_GL_GetProcAddress(symbolName);
}
