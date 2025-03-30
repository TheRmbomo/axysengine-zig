const std = @import("std");
const gl = @import("gl");

pub const default_vertex =
	\\#version 410
	\\in vec2 vp;
	\\uniform mat4 u_mvp;
	\\void main() {
	\\  gl_Position = u_mvp * vec4(vp, 0.0, 1.0);
	\\}
	;

pub const default_fragment =
	\\#version 410
	\\uniform vec3 u_color;
	\\void main() {
	\\  gl_FragColor = vec4(u_color, 1.0);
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
};

