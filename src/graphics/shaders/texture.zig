const std = @import("std");
const gl = @import("gl");

const graphics = @import("../index.zig");
const ecs = @import("../../ecs/index.zig");
const App = @import("../../app/App.zig");

const vertex =
    \\#version 410
    \\layout (location = 0) in vec2 vp;
    \\layout (location = 1) in vec2 aTexCoord;
    \\
    \\uniform mat4 u_mvp;
    \\
    \\out vec2 texCoord;
    \\
    \\void main() {
    \\  gl_Position = u_mvp * vec4(vp, 0.0, 1.0);
    \\  texCoord = aTexCoord;
    \\}
    ;

const fragment =
    \\#version 410
    \\in vec2 texCoord;
    \\
    \\uniform sampler2D u_tex;
    \\
    \\void main() {
    \\  vec4 texColor = texture(u_tex, texCoord);
    // \\  if (texColor.a > 0.118) discard;
    \\
    \\  gl_FragColor = texColor;
    // \\  gl_FragColor = vec4(vec3(0.0, 0.0, texColor.a), texColor.a);
    // \\  gl_FragColor = vec4(texCoord, 0.0, 1.0);
    \\}
    ;

pub const Context = struct{
    camera_id: ecs.EntityID,
    transform: *const graphics.Mat4,
    texture: graphics.Texture,
    // tile_size: graphics.Vec2,
};

pub fn register(app: *App) !struct{gl.Program, graphics.Shader} {
    const _program = try graphics.Shader.createProgram(app.allocator, vertex, fragment);
    const shader = graphics.Shader{
        .type = .texture,
        .program = _program,
        .load_fn = struct {
            pub fn load(
                _app: *const App,
                program: gl.Program,
                global_ctx: graphics.Shader.Context,
            ) !void {
                const ctx = global_ctx.texture;

                const l_mvp = gl.getUniformLocation(program, "u_mvp");
                const l_resolution = gl.getUniformLocation(program, "u_resolution");
                // const l_tile_size = gl.getUniformLocation(program, "u_tile_size");
                const l_tex = gl.getUniformLocation(program, "u_tex");

                const vpm = _app.world.getComponent(ctx.camera_id, graphics.Mat4, "view_projection_matrix")
                    orelse return error.InvalidCamera;
                vpm.mul(ctx.transform).load(l_mvp);

                ctx.texture.resolution().load(l_resolution);
                // ctx.tile_size.load(l_tile_size);

                gl.activeTexture(.texture_0);
                gl.bindTexture(ctx.texture.gl, .@"2d");
                gl.uniform1i(l_tex, 0);
            }
        }.load,
    };
    try app.registerShader("texture", shader);
    return .{_program, shader};
}
