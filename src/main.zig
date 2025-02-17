const std = @import("std");

const gl = @import("gl");
const sdl = @import("sdl2");

const App = @import("app.zig").App;
const Camera = @import("app.zig").Camera;
const world = @import("ecs/world.zig");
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

	app.onLeftDown = leftDown;
	app.onLeftUp = leftUp;
	// app.onLeftCick = leftClick;
	app.onRightClick = rightClick;

	app.onMouseMove = mouseMove;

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
		.update_projection = true,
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

pub fn leftDown(app: *App, _: i32, _: i32) !void {
	var hover_query_list = try app.world.query(systems.HoverQuery, systems.HeldQuery);
	defer hover_query_list.deinit();

	for (hover_query_list.items) |data| {
		try app.world.setComponent(data.id, "held", {});

		if (app.world.getComponent(data.id, glm.Vec2, "translate")) |translate| {
			var offset = translate.*;
			// var offset = app.screenToWorld(app.mouse);
			// offset.subWith(translate);
			offset.subWith(&app.screenToWorld(app.mouse));
			try app.world.setComponent(data.id, "hold_offset", offset);
		}
	}
}

pub fn leftUp(app: *App, _: i32, _: i32) !void {
	var held_query_list = try app.world.query(systems.HeldQuery, null);
	defer held_query_list.deinit();

	for (held_query_list.items) |data| {
		try app.world.removeComponent(data.id, void, "held");
		try app.world.removeComponent(data.id, glm.Vec2, "hold_offset");
	}
}

pub fn leftClick(app: *App, x: i32, y: i32) void {
	_ = app; _ = x; _ = y;
}

pub fn rightClick(app: *App, _: i32, _: i32) !void {
	if (app.world.querySingle(systems.HoverQuery, null) != null) return;

	const circle_geometry = geometry_map.get("circle");
	const default_shader = shader_map.get("default");

	if (circle_geometry == null or default_shader == null) { return; }

	_ = app.world.newEntity(.{
		.geometry = circle_geometry.?,
		.shader = default_shader.?,

		.translate = app.screenToWorld(app.mouse),
		.transform = glm.Mat4.identity,
		.update_transform = true,

		.collides = true,
		.collision_local_radius_sq = @as(f32, 0.25),

		.color = glm.Vec3.white,
		.primitive_type = circle_primitive.type,
	}) catch {};
}

pub fn mouseMove(app: *App, _: i32, _: i32) !void {
	var held_query_list = try app.world.query(systems.HeldQuery, null);
	defer held_query_list.deinit();

	for (held_query_list.items) |held_data| {
		if (app.world.matchComponents(held_data.id, struct{
			update_transform: *bool,
			translate: *glm.Vec2,
			hold_offset: *glm.Vec2,
		})) |data| {
			var new_position = app.screenToWorld(app.mouse);
			new_position.addWith(data.hold_offset);
			data.translate.* = new_position;
			data.update_transform.* = true;
		}
	}
}

test {
    std.testing.refAllDecls(@This());
}
