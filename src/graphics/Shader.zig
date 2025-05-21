const std = @import("std");
const Allocator = std.mem.Allocator;

const gl = @import("gl");

const App = @import("../app/App.zig");

pub const Context = union(enum) {
    none,
    default: @import("shaders/default.zig").Context,
    texture: @import("shaders/texture.zig").Context,
};

type: std.meta.Tag(Context),
program: gl.Program,
load_fn: *const fn (app: *const App, program: gl.Program, context: Context) anyerror!void,

pub fn load(self: *const @This(), app: *const App, ctx: Context) anyerror!void {
    gl.useProgram(self.program);
    return self.load_fn(app, self.program, ctx);
}

pub fn createProgram(allocator: Allocator, vertex: []const u8, fragment: []const u8) !gl.Program {
    const program = gl.createProgram();
    gl.attachShader(program, try compile(vertex, .vertex, allocator));
    gl.attachShader(program, try compile(fragment, .fragment, allocator));
    gl.linkProgram(program);
    return program;
}

pub fn compile(
    source: []const u8,
    shader_type: gl.ShaderType,
    allocator: std.mem.Allocator,
) !gl.Shader {
    const shader = gl.createShader(shader_type);

    gl.shaderSource(shader, 1, &[1][]const u8{source});
    gl.compileShader(shader);
    if (gl.getShader(shader, .compile_status) == 0) {
        const log_length = gl.getShader(shader, .info_log_length);
        if (log_length > 0) {
            const log = try gl.getShaderInfoLog(shader, allocator);
            defer allocator.free(log);
            std.debug.print("Shader failed to compile: {s}\n", .{log});
        }
        return error.InvalidShader;
    }

    return shader;
}
