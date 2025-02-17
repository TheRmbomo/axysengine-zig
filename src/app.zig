const std = @import("std");

const sdl = @import("sdl2");

const World = @import("ecs/world.zig").World;
const Entity = @import("ecs/entity.zig").Entity;

const gestures = @import("gestures.zig");
const glm = @import("glm/index.zig");

pub const Window = struct{
	width: i32,
	height: i32,
	window: sdl.Window,
};

pub const Camera = struct{
	projection_matrix: glm.Mat4,
	transform: glm.Mat4,
	view_projection_matrix: glm.Mat4,
	inverse_view_projection_matrix: glm.Mat4,
	update_projection: bool,
};

const WindowStack = std.SinglyLinkedList(Entity(Window));
const CameraStack = std.SinglyLinkedList(Entity(Camera));

const MouseHandler = ?*const fn (app: *App, x: i32, y: i32) error{OutOfMemory}!void;

pub const App = struct {
	running: bool = true,
	allocator: std.mem.Allocator,
	world: World,

	window: WindowStack = .{},
	camera: CameraStack = .{},

	mouse: glm.Vec2,
	mouse_last_pressed_left: ?error{Unsupported}!std.time.Instant = null,
	mouse_last_pressed_right: ?error{Unsupported}!std.time.Instant = null,

	onLeftDown: MouseHandler = null,
	onLeftUp: MouseHandler = null,
	onLeftCick: MouseHandler = null,
	onLeftHold: MouseHandler = null,
	onRightDown: MouseHandler = null,
	onRightUp: MouseHandler = null,
	onRightClick: MouseHandler = null,
	onRightHold: MouseHandler = null,

	onMouseMove: MouseHandler = null,

	// fps_window: [600]f32 = undefined,
	// fps_window_index: usize = 0,
	
	pub const WindowNode = WindowStack.Node;
	pub const CameraNode = CameraStack.Node;

	pub fn init(allocator: std.mem.Allocator) !App {
		return App{
			.allocator = allocator,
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

		app.pollEvents();
	}

	fn pollEvents(app: *App) void {
		while (sdl.pollEvent()) |ev| switch (ev) {
			.quit => app.running = false,
			.key_down => |key| {
				if (key.keycode == sdl.Keycode.escape) app.running = false;
			},
			.mouse_button_down,
			.mouse_button_up => |event| {
				if (gestures.handleMouseButton(event.button, event.state, switch (event.button) {
					.left => &app.mouse_last_pressed_left,
					.right => &app.mouse_last_pressed_right,
					else => null
				})) |gesture| switch (gesture) {
					.mouse_left_down => if (app.onLeftDown) |act| act(app, event.x, event.y) catch {},
					.mouse_left_click => {
						if (app.onLeftUp) |act| act(app, event.x, event.y) catch {};
						if (app.onLeftCick) |act| act(app, event.x, event.y) catch {};
					},
					.mouse_left_hold => {
						if (app.onLeftUp) |act| act(app, event.x, event.y) catch {};
						if (app.onLeftHold) |act| act(app, event.x, event.y) catch {};
					},
					.mouse_right_down => if (app.onRightDown) |act| act(app, event.x, event.y) catch {},
					.mouse_right_click => {
						if (app.onRightUp) |act| act(app, event.x, event.y) catch {};
						if (app.onRightClick) |act| act(app, event.x, event.y) catch {};
					},
					.mouse_right_hold => {
						if (app.onRightUp) |act| act(app, event.x, event.y) catch {};
						if (app.onRightHold) |act| act(app, event.x, event.y) catch {};
					},
				};
			},
			.mouse_motion => |event| {
				app.mouse.x = @floatFromInt(event.x);
				app.mouse.y = @floatFromInt(event.y);
				if (app.onMouseMove) |act| act(app, event.x, event.y) catch {};
			},

			.audio_device_added,
			.audio_device_removed,
			.key_map_changed,
			.window,
			.text_editing,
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

		const camera: Entity(Camera) = app.camera.first.?.data;
		camera.get(.inverse_view_projection_matrix).mul4x1With(&point4);
		return point4.vec2();
	}
};

