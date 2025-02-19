const std = @import("std");

const sdl = @import("sdl2");

const World = @import("ecs/world.zig").World;
const Entity = @import("ecs/entity.zig").Entity;

const systems = @import("systems.zig");

const glm = @import("glm/index.zig");

pub const Window = struct{
	width: i32,
	height: i32,
	window: sdl.Window,
};

pub const Camera = struct{
	translate: glm.Vec2 = .zero,
	scale: glm.Vec2 = .one,
	transform: glm.Mat4 = .identity,
	update_transform: bool = false,
	projection_matrix: glm.Mat4,
	view_projection_matrix: glm.Mat4 = .identity,
	inverse_view_projection_matrix: glm.Mat4 = .identity,
	update_projection: bool = true,
};

const WindowStack = std.SinglyLinkedList(Entity(Window));
const CameraStack = std.SinglyLinkedList(Entity(Camera));

const MouseButtonHandler = ?*const fn (app: *App, event: sdl.MouseButtonEvent) error{OutOfMemory}!void;
const MouseMotionHandler = ?*const fn (app: *App, event: sdl.MouseMotionEvent) error{OutOfMemory}!void;

pub const LastPressed = struct{
	time: error{Unsupported}!std.time.Instant,
	position: glm.Vec2,
};

pub const App = struct {
	running: bool = true,
	world: World,

	window: WindowStack = .{},
	screen_camera: ?Entity(Camera) = null,
	world_camera: ?Entity(Camera) = null,
	// camera: CameraStack = .{},

	mouse: glm.Vec2,
	mouse_last_pressed_left: ?LastPressed = null,
	mouse_last_pressed_right: ?LastPressed = null,
	mouse_dragging_left: bool = false,
	mouse_dragging_right: bool = false,

	onLeftDown: MouseButtonHandler = null,
	onLeftUp: MouseButtonHandler = null,
	onLeftCick: MouseButtonHandler = null,
	onLeftHold: MouseButtonHandler = null,
	onRightDown: MouseButtonHandler = null,
	onRightUp: MouseButtonHandler = null,
	onRightClick: MouseButtonHandler = null,
	onRightHold: MouseButtonHandler = null,

	onMouseMove: MouseMotionHandler = null,
	onLeftDrag: MouseMotionHandler = null,
	onRightDrag: MouseMotionHandler = null,

	// fps_window: [600]f32 = undefined,
	// fps_window_index: usize = 0,
	
	pub const WindowNode = WindowStack.Node;
	pub const CameraNode = CameraStack.Node;

	pub fn init(allocator: std.mem.Allocator) !App {
		return App{
			.world = try World.init(allocator),
			.mouse = .zero,
		};
	}

	pub fn deinit(self: *App) void {
		self.world.deinit();
	}

	pub fn update(app: *App, dt: u64) void {
		_ = dt;

		// const f_dt: f32 = @floatFromInt(dt);
		// app.fps_window[app.fps_window_index] = 1e9 / f_dt;
		// app.fps_window_index = (app.fps_window_index + 1) % app.fps_window.len;
		//
		// var sum: f32 = 0;
		// for (app.fps_window) |frames| { sum += frames; }
		// std.debug.print("{d}\n", .{sum/app.fps_window.len});

		app.pollEvents() catch {};
	}

	fn pollEvents(app: *App) !void {
		while (sdl.pollEvent()) |ev| switch (ev) {
			.quit => app.running = false,

			.key_down => |key| {
				if (key.keycode == sdl.Keycode.escape) {
					app.running = false;
					return;
				}

				if (key.keycode == sdl.Keycode.d) {
					var hover_query_list = try app.world.query(systems.HoverQuery, null);
					defer hover_query_list.deinit();
					for (hover_query_list.items) |data| _ = app.world.remove(data.id);
				}
			},
			.key_up => |_| {
			},

			.text_input => {},
			.text_editing => {},

			.mouse_button_down => |event| {
				switch (event.button) {
					.left => {
						app.mouse_last_pressed_left = .{
							.time = std.time.Instant.now(),
							.position = .{ .x = @floatFromInt(event.x), .y = @floatFromInt(event.y) },
						};
						if (app.onLeftDown) |act| try act(app, event);
					},
					.right => {
						app.mouse_last_pressed_right = .{
							.time = std.time.Instant.now(),
							.position = .{ .x = @floatFromInt(event.x), .y = @floatFromInt(event.y) },
						};
						if (app.onRightDown) |act| try act(app, event);
					},
					else => {}
				}
			},
			
			.mouse_button_up => |event| {
				switch (event.button) {
					.left => {
						if (app.onLeftUp) |act| try act(app, event);
						defer app.mouse_last_pressed_left = null;

						if (app.mouse_dragging_left) {
							app.mouse_dragging_left = false;
							return;
						}

						if (app.mouse_last_pressed_left) |last_pressed| {
							const last_pressed_time = last_pressed.time catch return;
							const now = std.time.Instant.now() catch return;

							if (now.since(last_pressed_time) >= 200 * std.time.ns_per_ms) {
								if (app.onLeftHold) |act| try act(app, event);
								return;
							}
						}

						if (app.onLeftCick) |act| try act(app, event);
					},
					.right => {
						if (app.onRightUp) |act| try act(app, event);
						defer app.mouse_last_pressed_right = null;

						if (app.mouse_dragging_right) {
							app.mouse_dragging_right = false;
							return;
						}

						if (app.mouse_last_pressed_right) |last_pressed| {
							const last_pressed_time = last_pressed.time catch return;
							const now = std.time.Instant.now() catch return;

							if (now.since(last_pressed_time) >= 200 * std.time.ns_per_ms) {
								if (app.onRightHold) |act| try act(app, event);
								return;
							}
						}

						if (app.onRightClick) |act| try act(app, event);
					},
					else => {}
				}
			},

			.mouse_motion => |event| {
				app.mouse.x = @floatFromInt(event.x);
				app.mouse.y = @floatFromInt(event.y);
				if (app.onMouseMove) |act| try act(app, event);

				if (app.mouse_last_pressed_left) |last_left| {
					var delta_position_sq: f32 = 0;
					var delta_time: u64 = 0;

					if (!app.mouse_dragging_left) {
						const delta_position = app.mouse.sub(&last_left.position);
						delta_position_sq = delta_position.len2();

						const then = last_left.time catch return;
						const now = std.time.Instant.now() catch return;
						delta_time = now.since(then);
					}

					if (
						app.mouse_dragging_left
						or delta_time > 200 * std.time.ns_per_ms
						or delta_position_sq > 100
					) {
						app.mouse_dragging_left = true;
						if (app.onLeftDrag) |act| try act(app, event);
					}
				}

				if (app.mouse_last_pressed_right) |last_right| {
					var delta_position_sq: f32 = 0;
					var delta_time: u64 = 0;

					if (!app.mouse_dragging_right) {
						const delta_position = app.mouse.sub(&last_right.position);
						delta_position_sq = delta_position.len2();
						const then = last_right.time catch return;
						const now = std.time.Instant.now() catch return;
						delta_time = now.since(then);
					}

					if (
						app.mouse_dragging_right
						or delta_time > 200 * std.time.ns_per_ms
						or delta_position_sq > 100
					) {
						app.mouse_dragging_right = true;
						if (app.onRightDrag) |act| try act(app, event);
					}
				}
			},

			.audio_device_added,
			.audio_device_removed,
			.key_map_changed,
			.window,
			=> {},

			else => std.debug.print("{any}\n", .{ev}),
		};
	}

	pub fn screenToWorld(app: *const App, screen_point: glm.Vec2) glm.Vec2 {
		const window: Entity(Window) = app.window.first.?.data;
		const f_w: f32 = @floatFromInt(window.get(.width).*);
		const f_h: f32 = @floatFromInt(window.get(.height).*);

		var point4 = glm.Vec4{
			.x = 2 * screen_point.x / f_w - 1,
			.y = 1 - 2 * screen_point.y / f_h,
			.z = 0, .w = 1,
		};

		app.world_camera.?.get(.inverse_view_projection_matrix).mul4x1With(&point4);
		return point4.vec2();
	}
};

