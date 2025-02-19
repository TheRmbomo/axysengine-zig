const std = @import("std");

const gl = @import("gl");
const sdl = @import("sdl2");

const App = @import("app.zig").App;
const Camera = @import("app.zig").Camera;
const world = @import("ecs/world.zig");
const EntityID = @import("ecs/world.zig").EntityID;
const Geometry = @import("gl/geometry.zig").Geometry;
const createGeometry = @import("gl/geometry.zig").createGeometry;
const primitives = @import("gl/primitives.zig");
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
	app.onLeftCick = leftClick;
	app.onRightDown = rightDown;
	app.onRightClick = rightClick;

	app.onRightDrag = rightDrag;
	// app.onMouseMove = mouseMove;

	const window_entity = try app.world.newEntity(Window{
		.width = @as(i32, window_width),
		.height = @as(i32, window_height),
		.window = window,
	});

	var window_node = App.WindowNode{ .data = window_entity };
	app.window.prepend(&window_node);

	app.screen_camera = try app.world.newEntity(Camera{
		.translate = .{ .x = -window_width, .y = window_height },
		.scale = .{ .x = 1, .y = -1 },
		.update_transform = true,
		.projection_matrix = glm.Mat4.orthographicSymmetric(window_width, window_height),
	});

	app.world_camera = try app.world.newEntity(Camera{
		.projection_matrix = glm.Mat4.orthographicSymmetric(world_width, world_height),
	});

	// var camera_node = App.CameraNode{ .data = camera };
	// app.camera.prepend(&camera_node);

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

	const square_geometry = try createGeometry(allocator, primitives.square);
	defer square_geometry.deinit(allocator);

	const rectangle_geometry = try createGeometry(allocator, primitives.rectangle);
	defer rectangle_geometry.deinit(allocator);

	const circle_geometry = try createGeometry(allocator, primitives.circle);
	defer circle_geometry.deinit(allocator);

	try geometry_map.put(allocator, "circle", circle_geometry);

	_ = app.world.newEntity(.{
		.geometry = square_geometry,
		.shader = default_shader,

		.local_translate = glm.Vec2{ .x = 0.5, .y = 0.5 },
		.translate = glm.Vec2.zero,
		.scale = glm.Vec2{ .x = 100, .y = 100 },
		.transform = glm.Mat4.identity,
		.update_transform = true,

		// .collides = true,
		// .collision_local_radius_sq = @as(f32, 0.25),

		.camera = app.screen_camera.?.id,
		.color = glm.Vec3.white,
		.primitive_type = primitives.square.type,
	}) catch {};

	var timer = try std.time.Timer.start();
	while (app.running) {
		const dt = timer.lap();

		try systems.updateTransforms(&app);
		try systems.updateSprings(&app, dt);
		try systems.updateCamera(&app);

		try systems.findIntersections(&app);
		try systems.updateHeld(&app);

		try systems.render(&app);
		try systems.swapWindow(&app);

		app.update(dt);
	}
}

pub fn leftDown(app: *App, _: sdl.MouseButtonEvent) !void {
	var hover_query_list = try app.world.query(systems.HoverQuery, systems.HeldQuery);
	defer hover_query_list.deinit();

	for (hover_query_list.items) |data| {
		try app.world.setComponent(data.id, "held", {});

		if (app.world.getComponent(data.id, glm.Vec2, "translate")) |translate| {
			var offset = translate.*;
			offset.subWith(&app.screenToWorld(app.mouse));
			try app.world.setComponent(data.id, "hold_offset", offset);
		}
	}
}

pub fn leftUp(app: *App, _: sdl.MouseButtonEvent) !void {
	var held_query_list = try app.world.query(systems.HeldQuery, null);
	defer held_query_list.deinit();

	for (held_query_list.items) |held| {
		var spring_query_list = try app.world.query(struct{
			spring_target: *EntityID,
			field: *[]const u8,
			velocity: *glm.Vec2,
		}, null);
		defer spring_query_list.deinit();

		for (spring_query_list.items) |spring| {
			if (spring.spring_target.* == held.id) {
				if (std.mem.eql(u8, spring.field.*, "translate")) {
					spring.velocity.* = .zero;
				}
			}
		}

		try app.world.removeComponent(held.id, void, "held");
		try app.world.removeComponent(held.id, glm.Vec2, "hold_offset");
	}
}

var camera_position_on_right_click: ?glm.Vec2 = null;

pub fn leftClick(app: *App, _: sdl.MouseButtonEvent) !void {
	if (app.world.querySingle(struct{
		id: EntityID,
		hovered: void,
	}, null)) |hovered| {
		var query_list = try app.world.query(struct{
			spring_target: *EntityID,
			field: *[]const u8,
		}, null);
		defer query_list.deinit();

		for (query_list.items) |spring| {
			if (spring.spring_target.* == hovered.id) {
				if (std.mem.eql(u8, spring.field.*, "translate")) {
					return;
				}
			}
		}

		_ = try app.world.newEntity(systems.Spring{
			.spring_target = hovered.id,
			.field = @as([]const u8, "translate"),
		});
	}
}

pub fn rightDown(app: *App, _: sdl.MouseButtonEvent) !void {
	camera_position_on_right_click = app.world_camera.?.get(.translate).*;
}

pub fn rightClick(app: *App, _: sdl.MouseButtonEvent) !void {
	if (app.world.querySingle(systems.HoverQuery, null) != null) return;

	const circle_geometry = geometry_map.get("circle");
	const default_shader = shader_map.get("default");

	if (circle_geometry == null or default_shader == null) { return; }

	_ = app.world.newEntity(.{
		.geometry = circle_geometry.?,
		.shader = default_shader.?,

		.translate = app.screenToWorld(app.mouse),
		.scale = glm.Vec2.one,
		.transform = glm.Mat4.identity,
		.update_transform = true,

		.collides = true,
		.collision_local_radius_sq = @as(f32, 0.25),

		.camera = app.world_camera.?.id,
		.color = glm.Vec3.white,
		.primitive_type = primitives.circle.type,
	}) catch {};
}

pub fn rightDrag(app: *App, event: sdl.MouseMotionEvent) !void {
	const camera = app.world_camera.?;
	if (event.button_state.getPressed(.right)) {
		const start = app.screenToWorld(app.mouse_last_pressed_right.?.position);
		var current = app.screenToWorld(app.mouse);
		current.subWith(&start);

		const final = camera_position_on_right_click.?.add(&current);
		try camera.set(.translate, final);
		try camera.set(.update_transform, true);
	}
}

test {
    std.testing.refAllDecls(@This());
}
