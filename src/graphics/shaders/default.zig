const std = @import("std");
const gl = @import("gl");

const graphics = @import("../index.zig");
const ecs = @import("../../ecs/index.zig");
const App = @import("../../app/App.zig");

const vertex =
    \\#version 410
    \\in vec2 vp;
    \\
    \\uniform mat4 u_mvp;
    \\
    \\void main() {
    \\  gl_Position = u_mvp * vec4(vp, 0.0, 1.0);
    \\}
    ;

const fragment =
    \\#version 410
    \\uniform vec4 u_color;
    \\
    \\void main() {
    \\  gl_FragColor = u_color;
    \\}
    ;

pub const Context = struct{
    camera_id: ecs.EntityID,
    transform: *const graphics.Mat4,
    color: graphics.Vec4,
};

pub fn register(app: *App) !struct{gl.Program, graphics.Shader} {
    const _program = try graphics.Shader.createProgram(app.allocator, vertex, fragment);
    const shader = graphics.Shader{
        .type = .default,
        .program = _program,
        .load_fn = struct {
            pub fn load(
                _app: *const App,
                program: gl.Program,
                global_ctx: graphics.Shader.Context,
            ) !void {
                const ctx = global_ctx.default;

                const l_mvp = gl.getUniformLocation(program, "u_mvp");
                const l_color = gl.getUniformLocation(program, "u_color");

                const vpm = _app.world.getComponent(ctx.camera_id, graphics.Mat4, "view_projection_matrix")
                    orelse return error.InvalidCamera;
                vpm.mul(ctx.transform).load(l_mvp);

                ctx.color.load(l_color);
            }
        }.load,
    };
    try app.registerShader("default", shader);
    return .{_program, shader};
}
