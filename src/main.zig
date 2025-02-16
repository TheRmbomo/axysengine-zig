const std = @import("std");

const gl = @import("gl");
const sdl = @import("sdl2");

const App = @import("app.zig").App;
const Camera = @import("app.zig").Camera;
const QueryItem = @import("ecs/world.zig").QueryItem;
const Geometry = @import("gl/geometry.zig").Geometry;
const createGeometry = @import("gl/geometry.zig").createGeometry;
const circle_primitive = @import("gl/primitives.zig").circle;
const rectangle_primitive = @import("gl/primitives.zig").rectangle;
const shd = @import("gl/shader.zig");
const glm = @import("glm/index.zig");
const init = @import("init.zig").init;
const systems = @import("systems.zig");
const Window = @import("app.zig").Window;

var geometry_map: std.StringHashMapUnmanaged(Geometry) = .{};
var shader_map: std.StringHashMapUnmanaged(systems.Shader) = .{};

pub fn main() !void {
	const window_width, const window_height = .{1280, 720};
	const aspect = @as(comptime_float, window_width)/@as(comptime_float, window_height);
	const world_height = 2.5;
	const world_width = aspect * world_height;

	const window, const context = try init(window_width, window_height);
	defer sdl.quit();
	defer window.destroy();
	defer sdl.c.SDL_GL_DeleteContext(context);
	
	var gpa = std.heap.GeneralPurposeAllocator(.{}){};
	const allocator = gpa.allocator();

	var app = try App.init(allocator);
	defer app.deinit();

	app.on_right_click = rightClick;

	const window_entity = try app.world.newEntity(Window{
		.width = @as(i32, window_width),
		.height = @as(i32, window_height),
		.window = window,
	});

	var window_node = App.WindowNode{ .data = window_entity };
	app.window.prepend(&window_node);

	const camera = try app.world.newEntity(Camera{
		.projection_matrix = glm.Mat4.orthographicSymmetric(world_width, world_height),
		.transform = glm.Mat4.identity,
		.view_projection_matrix = glm.Mat4.identity,
		.inverse_view_projection_matrix = glm.Mat4.identity,
		.needs_update = true,
	});

	var camera_node = App.CameraNode{ .data = camera };
	app.camera.prepend(&camera_node);

	const vertex = try shd.compile(shd.default_vertex, .vertex, allocator);
	const fragment = try shd.compile(shd.default_fragment, .fragment, allocator);

	const default_program = gl.createProgram();
	gl.attachShader(default_program, vertex);
	gl.attachShader(default_program, fragment);
	gl.linkProgram(default_program);

	const default_shader = systems.Shader{
		.program = default_program,
		.locations = &[_]?u32{
			gl.getUniformLocation(default_program, "u_mvp"),
			gl.getUniformLocation(default_program, "u_color"),
		},
	};

	try shader_map.put(allocator, "default", default_shader);

	const rectangle_geometry = try createGeometry(allocator, rectangle_primitive);
	defer rectangle_geometry.deinit(allocator);

	const circle_geometry = try createGeometry(allocator, circle_primitive);
	defer circle_geometry.deinit(allocator);

	try geometry_map.put(allocator, "circle", circle_geometry);

	var timer = try std.time.Timer.start();
	while (app.running) {
		const dt = timer.lap();

		try systems.updateTransform(&app, dt);
		try systems.updateCamera(&app, dt);

		try systems.findIntersections(&app);

		try systems.render(&app, dt);
		try systems.swapWindow(&app, dt);

		app.update(dt);
	}
}

pub fn rightClick(app: *App, x: i32, y: i32) void {
	const circle_geometry = geometry_map.get("circle");
	const default_shader = shader_map.get("default");

	if (circle_geometry == null or default_shader == null) { return; }

	const window = app.window.first.?.data;
	const camera = app.camera.first.?.data;
	const ivp: *glm.Mat4 = camera.get(.inverse_view_projection_matrix);

	const f_x: f32 = @floatFromInt(x);
	const f_y: f32 = @floatFromInt(y);
	const f_w: f32 = @floatFromInt(window.get(.width).*);
	const f_h: f32 = @floatFromInt(window.get(.height).*);

	var point = glm.Vec4{
		.x = 2 * f_x / f_w - 1,
		.y = 1 - 2 * f_y / f_h,
		.z = 0, .w = 1,
	};
	ivp.mul4x1With(&point);

	_ = app.world.newEntity(.{
		.geometry = circle_geometry.?,
		.shader = default_shader.?,

		.translate = point.vec2(),
		.transform = glm.Mat4.identity,
		.needs_update = true,

		.collides = true,
		.collision_local_radius_sq = @as(f32, 0.25),

		.color = glm.Vec3.white,
		.primitive_type = circle_primitive.type,
	}) catch {};
}

test {
    std.testing.refAllDecls(@This());
}
