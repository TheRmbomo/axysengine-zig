const std = @import("std");
const gl = @import("gl");
const glm = @import("../glm/index.zig");
const App = @import("../app/index.zig").App;
const EntityID = @import("../ecs/world.zig").EntityID;

pub const default_vertex =
    \\#version 410
    \\in vec2 vp;
    \\
    \\uniform mat4 u_mvp;
    \\
    \\void main() {
    \\  gl_Position = u_mvp * vec4(vp, 0.0, 1.0);
    \\}
    ;

pub const default_fragment =
    \\#version 410
    \\uniform vec3 u_color;
    \\
    \\void main() {
    \\  gl_FragColor = vec4(u_color, 1.0);
    \\}
    ;

pub const texture_vertex =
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

pub const texture_fragment =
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

pub fn compile(
    source: []const u8,
    shader_type: gl.ShaderType,
    allocator: std.mem.Allocator,
) error{InvalidShader, OutOfMemory}!gl.Shader {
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

pub const Shader = struct {
    program: gl.Program,
    locations: []const ?u32,
    load: *const fn (
        context: Context,
        app: *const App, shader: *const Shader,
        id: EntityID, model_transform: *const glm.Mat4,
    ) anyerror!void,

    pub const Context = std.StringHashMapUnmanaged(*const anyopaque);
};

