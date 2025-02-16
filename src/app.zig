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
	needs_update: bool,
};

const WindowStack = std.SinglyLinkedList(Entity(Window));
const CameraStack = std.SinglyLinkedList(Entity(Camera));

pub const App = struct {
	running: bool = true,
	allocator: std.mem.Allocator,
	world: World,

	window: WindowStack = .{},
	camera: CameraStack = .{},

	mouse: glm.Vec2,
	mouse_last_pressed_left: ?error{Unsupported}!std.time.Instant = null,
	mouse_last_pressed_right: ?error{Unsupported}!std.time.Instant = null,

	on_right_click: ?*const fn (app: *App, x: i32, y: i32) void = null,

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
					.mouse_right_click => if (app.on_right_click) |on_right_click| on_right_click(
						app, event.x, event.y,
					),
					else => {}
				};
			},
			.mouse_motion => |event| {
				app.mouse.x = @floatFromInt(event.x);
				app.mouse.y = @floatFromInt(event.y);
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
};

