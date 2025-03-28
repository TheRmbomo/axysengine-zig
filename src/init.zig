const sdl = @import("sdl2");
const gl = @import("gl");

pub fn init(width: usize, height: usize)!struct { sdl.Window, ?*anyopaque } {
	try sdl.init(.{
		.video = true,
		.events = true,
		.audio = true,
	});

	const window = try sdl.createWindow(
		"AxysEngine",
		.{ .centered = {} }, .{ .centered = {} },
		width, height,
		.{ .context = .opengl, .vis = .shown },
	);

	const context = sdl.c.SDL_GL_CreateContext(window.ptr);

	try gl.loadExtensions(void, getProcAddress);
	gl.clearColor(0x.1, 0x.1, 0x.1, 0x1);
	gl.enable(.depth_test);

	_ = sdl.c.SDL_GL_SetSwapInterval(@as(c_int, 0));

	return .{window, context};
}

fn getProcAddress(comptime _: type, symbolName: [:0]const u8) ?*const anyopaque {
	return sdl.c.SDL_GL_GetProcAddress(symbolName);
}
