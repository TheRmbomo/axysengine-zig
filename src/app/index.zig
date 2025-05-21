const std = @import("std");
const sdl = @import("sdl2");

const graphics = @import("../graphics/index.zig");

pub const App = @import("App.zig");
pub const Node = @import("Node.zig");
pub const Link = @import("Link.zig");

pub const Window = struct {
    width: usize,
    height: usize,
    sdl: sdl.Window,
    context: ?*anyopaque,

    pub fn destroy(self: Window) void {
        self.sdl.destroy();
        sdl.c.SDL_GL_DeleteContext(self.context);
    }

    pub fn swap(self: Window) void {
        sdl.gl.swapWindow(self.sdl);
    }
};

// const HandlerErrs = error{OutOfMemory};
const HandlerErrs = anyerror;
pub const MouseButtonHandler = ?*const fn (app: *App, event: sdl.MouseButtonEvent) HandlerErrs!void;
pub const MouseMotionHandler = ?*const fn (app: *App, event: sdl.MouseMotionEvent) HandlerErrs!void;

pub const LastPressed = struct{
    time: error{Unsupported}!std.time.Instant,
    position: graphics.Vec2,
};

pub const Cursor = struct {
    start: usize = 0,
    len: isize = 0,
    column: usize = 0,
    line_width: f32 = 0,
};
