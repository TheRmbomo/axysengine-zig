const std = @import("std");

const gl = @import("gl");
const sdl = @import("sdl2");

const App = @import("app.zig").App;
const Camera = @import("app.zig").OrthoCamera;
const world = @import("ecs/world.zig");
const EntityID = @import("ecs/world.zig").EntityID;
const Geometry = @import("gl/geometry.zig").Geometry;
const createGeometry = @import("gl/geometry.zig").createGeometry;
const primitives = @import("gl/primitives.zig");
const shd = @import("gl/shader.zig");
const glm = @import("glm/index.zig");
const init = @import("init.zig").init;
const systems = @import("systems.zig");
const ui = @import("ui.zig");
const springs = @import("springs.zig");
const Window = @import("app.zig").Window;

var geometry_map: std.StringHashMapUnmanaged(Geometry) = .{};
var shader_map: std.StringHashMapUnmanaged(systems.Shader) = .{};

pub fn main() !void {
	const window_width, const window_height = .{1280, 720};

	const window, const context = try init(window_width, window_height);
	defer sdl.quit();
	defer window.destroy();
	defer sdl.c.SDL_GL_DeleteContext(context);
	
	var gpa = std.heap.GeneralPurposeAllocator(.{}){};
	const allocator = gpa.allocator();

	var app = try App.init(allocator, .{
		.width = @as(i32, window_width),
		.height = @as(i32, window_height),
		.sdl_id = window,
	});
	defer app.deinit();
	
	app.onLeftDown = leftDown;
	app.onLeftUp = leftUp;
	app.onLeftCick = leftClick;
	app.onRightDown = rightDown;
	app.onRightClick = rightClick;

	app.onRightDrag = rightDrag;
	// app.onMouseMove = mouseMove;

	// app.window = try app.world.newEntity(Window{
		// .width = @as(i32, window_width),
		// .height = @as(i32, window_height),
		// .window = window,
	// });

	// var window_node = App.WindowNode{ .data = window_entity };
	// app.window.prepend(&window_node);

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
	try geometry_map.put(allocator, "square", square_geometry);

	const rectangle_geometry = try createGeometry(allocator, primitives.rectangle);
	defer rectangle_geometry.deinit(allocator);
	try geometry_map.put(allocator, "rectangle", rectangle_geometry);

	const circle_geometry = try createGeometry(allocator, primitives.circle);
	defer circle_geometry.deinit(allocator);
	try geometry_map.put(allocator, "circle", circle_geometry);

	try createSquare(&app, .{ .x = 0.5, .y = 0.5 }, .{ .x = 10, .y = 10 }, .white);
	try createSquare(&app, .{ .x = -0.5, .y = 0.5 }, .{
		.x = @as(f32, @floatFromInt(window_width)) - 10,
		.y = 10,
	}, .green);
	try createSquare(&app, .{ .x = -0.5, .y = -0.5 }, .{
		.x = @as(f32, @floatFromInt(window_width)) - 10,
		.y = @as(f32, @floatFromInt(window_height)) - 10,
	}, .blue);
	try createSquare(&app, .{ .x = 0.5, .y = -0.5 }, .{
		.x = 10,
		.y = @as(f32, @floatFromInt(window_height)) - 10
	}, .red);

	var timer = try std.time.Timer.start();
	while (app.running) {
		const dt = timer.lap();
		const dt_s = @as(f32, @floatFromInt(dt))/std.time.ns_per_s;

		try systems.updateTransforms(&app);
		try springs.updateSprings(&app, dt_s);
		try systems.updateCamera(&app);

		try systems.findIntersections(&app);
		try systems.updateHeld(&app);

		try systems.render(&app);
		try systems.swapWindow(&app);

		app.update(dt);
	}
}

fn createSquare(app: *App, local_translate: glm.Vec2, translate: glm.Vec2, color: glm.Vec3) !void {
	const square_geometry = geometry_map.get("square") orelse return;
	const default_shader = shader_map.get("default") orelse return;

	const render_node: *App.RenderNode = try app.render_allocator.create();

	const square = app.world.newEntity(.{
		.geometry = square_geometry,
		.shader = default_shader,

		.local_translate = local_translate,
		.translate = translate,
		.scale = glm.Vec2{ .x = 10, .y = 10 },
		.transform = glm.Mat4.identity,
		.inverse_transform = glm.Mat4.identity,
		.update_transform = {},

		.camera = app.screen_camera,
		.render_node = render_node,
		.color = color,
		.primitive_type = primitives.square.type,
	}) catch return;

	render_node.* = .{ .data = square };
	app.render_list.prepend(render_node);
}

pub fn leftDown(app: *App, _: sdl.MouseButtonEvent) !void {
	var hover_query_list = try app.world.queryIds(struct{
		id: EntityID,
		hovered: void,
		holdable: void,
	}, systems.HeldQuery);
	defer hover_query_list.deinit();

	for (hover_query_list.items) |id| {
		try app.world.setFlag(id, "held");

		if (app.world.matchComponents(id, struct{
			translate: *glm.Vec2,
			camera: *EntityID,
		})) |item_data| {
			var offset = item_data.translate.*;
			offset.subWith(&app.screenToCamera(item_data.camera.*, app.mouse));
			try app.world.setComponent(id, "hold_offset", offset);
		}

        if (app.world.getComponent(id, *App.RenderNode, "render_node")) |render_node| {
            app.render_list.remove(render_node.*);
            app.render_list.prepend(render_node.*);
        }
	}
}

pub fn leftUp(app: *App, _: sdl.MouseButtonEvent) !void {
	var held_query_list = try app.world.query(systems.HeldQuery, null);
	defer held_query_list.deinit();

	for (held_query_list.items) |held| {
		try app.world.unsetFlag(held.id, "held");
		try app.world.removeComponent(held.id, glm.Vec2, "hold_offset");
	}
}

var camera_position_on_right_click: glm.Vec2 = .zero;

pub fn leftClick(app: *App, _: sdl.MouseButtonEvent) !void {
	if (app.world.querySingle(systems.HoveredQuery, null)) |hovered| {
		if (!app.world.hasFlag(hovered.id, "expandable")) return;

		// try systems.startCameraInterpolation(app, hovered.id, app.screen_camera);
		// try ui.changeCameras(app, hovered.id, app.screen_camera);
	}
}

pub fn rightDown(app: *App, _: sdl.MouseButtonEvent) !void {
	camera_position_on_right_click = app.world.getComponent(app.world_camera, glm.Vec2, "translate").?.*;
}

var node_id: u64 = 0;

pub fn rightClick(app: *App, _: sdl.MouseButtonEvent) !void {
	if (app.world.querySingle(systems.HoveredQuery, null) != null) return;

	const circle_geometry = geometry_map.get("circle") orelse return;
	const default_shader = shader_map.get("default") orelse return;

	const render_node: *App.RenderNode = try app.render_allocator.create();

	const node = app.world.newEntity(.{
        .node_id = node_id,
		.geometry = circle_geometry,
		.shader = default_shader,

		.translate = app.screenToCamera(app.world_camera, app.mouse),
		.scale = glm.Vec2.one,
		.transform = glm.Mat4.identity,
		.inverse_transform = glm.Mat4.identity,
		.update_transform = {},

		.collides = {},
		.collision_local_radius_sq = @as(f32, 0.25),

		.camera = app.world_camera,
		.render_node = render_node,
		.color = glm.Vec3.blue,
		.primitive_type = primitives.circle.type,

		.expandable = {},
		.holdable = {},
	}) catch return;
    node_id += 1;

	render_node.* = .{ .data = node };
	app.render_list.prepend(render_node);
}

pub fn rightDrag(app: *App, event: sdl.MouseMotionEvent) !void {
	if (event.button_state.getPressed(.right)) {
		const start = app.screenToCamera(app.world_camera, app.mouse_last_pressed_right.?.position);
		var current = app.screenToCamera(app.world_camera, app.mouse);
		current.subWith(&start);

		const final = camera_position_on_right_click.add(&current);
		try app.world.setComponent(app.world_camera, "translate", final);
		try app.world.setFlag(app.world_camera, "update_transform");
		try app.world.setFlag(app.world_camera, "update_projection");
	}
}

test {
    std.testing.refAllDecls(@This());
}
