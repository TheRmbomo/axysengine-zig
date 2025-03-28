const std = @import("std");

const sdl = @import("sdl2");

const World = @import("ecs/world.zig").World;
const EntityID = @import("ecs/world.zig").EntityID;

const systems = @import("systems.zig");

const glm = @import("glm/index.zig");
const gl = @import("gl");

pub const Window = struct{
	width: i32,
	height: i32,
	sdl_id: sdl.Window,
};

pub const OrthoCamera = struct{
	translate: glm.Vec2 = .zero,
	scale: glm.Vec2 = .one,
	transform: glm.Mat4 = .identity,
	inverse_transform: glm.Mat4 = .identity,
	update_transform: void = {},

	projection_scale: glm.Vec2,
	view_projection_matrix: glm.Mat4 = .identity,
	inverse_view_projection_matrix: glm.Mat4 = .identity,
	update_projection: void = {},

	// frame_buffer: gl.Framebuffer = .invalid,
	// render_buffer: ?gl.Renderbuffer = null,
};

const HandlerErrs = error{OutOfMemory, MissingComponent};
const MouseButtonHandler = ?*const fn (app: *App, event: sdl.MouseButtonEvent) HandlerErrs!void;
const MouseMotionHandler = ?*const fn (app: *App, event: sdl.MouseMotionEvent) HandlerErrs!void;

pub const LastPressed = struct{
	time: error{Unsupported}!std.time.Instant,
	position: glm.Vec2,
};

pub const App = struct {
	running: bool = true,
	world: World,

	window: Window,
	screen_camera: EntityID,
	world_camera: EntityID,
	// frame_buffers: [2]gl.UInt = undefined,

	render_allocator: std.heap.MemoryPool(RenderNode),
	render_list: std.DoublyLinkedList(u64) = .{},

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

	pub const RenderNode = std.DoublyLinkedList(u64).Node;

	// fps_window: [600]f32 = undefined,
	// fps_window_index: usize = 0,
	
	pub fn init(allocator: std.mem.Allocator, window: Window) !App {
		const aspect = @as(f32, @floatFromInt(window.width))/@as(f32, @floatFromInt(window.height));
		const world_height = 2.5;
		const world_width = aspect * world_height;

		var app = App{
			.world = try .init(allocator),
			.mouse = .zero,
			.window = window,
			.screen_camera = undefined,
			.world_camera = undefined,
			.render_allocator = .init(allocator),
		};

		// const u_window_width: usize = @intCast(window.width);
		// const u_window_height: usize = @intCast(window.height);
	
		// const screen_texture = gl.genTexture();
		// gl.bindTexture(screen_texture, .@"2d");
		// gl.binding.texParameteri(gl.binding.TEXTURE_2D, gl.binding.TEXTURE_WRAP_S, gl.binding.REPEAT);
		// gl.binding.texParameteri(gl.binding.TEXTURE_2D, gl.binding.TEXTURE_WRAP_T, gl.binding.REPEAT);
		// gl.binding.texParameteri(gl.binding.TEXTURE_2D, gl.binding.TEXTURE_MIN_FILTER, gl.binding.LINEAR);
		// gl.binding.texParameteri(gl.binding.TEXTURE_2D, gl.binding.TEXTURE_MAG_FILTER, gl.binding.LINEAR);
		// gl.textureImage2D(.@"2d", 0, .rgb, u_window_width, u_window_height, .rgb, .unsigned_byte, null);
		//
		// const screen_render_buffer = gl.genRenderbuffer();
		// gl.bindRenderbuffer(screen_render_buffer, .buffer);
		// gl.renderbufferStorage(
		// screen_render_buffer, .buffer, .depth_stencil, u_window_width, u_window_height
		// );
		//
		// const screen_frame_buffer = gl.genFramebuffer();
		// gl.bindFramebuffer(screen_frame_buffer, .buffer);
		// gl.framebufferTexture2D(screen_frame_buffer, .buffer, .color0, .@"2d", screen_texture, 0);
		// gl.framebufferRenderbuffer(
		// screen_frame_buffer, .buffer, .depth_stencil, .buffer, screen_render_buffer
		// );
		//
		// std.debug.assert(gl.checkFramebufferStatus(.buffer) == .complete);

		// app.frame_buffers = .{0, @intFromEnum(screen_frame_buffer)};

		app.screen_camera = try app.world.newEntity(OrthoCamera{
			.translate = .{
				.x = -@as(f32, @floatFromInt(window.width)) / 2,
				.y = @as(f32, @floatFromInt(window.height)) / 2,
			},
			.scale = .{ .x = 1, .y = -1 },
			.projection_scale = (glm.Vec2{
				.x = @as(f32, @floatFromInt(window.width)) / 2,
				.y = @as(f32, @floatFromInt(window.height)) / 2,
			}).inverse(),

			// .frame_buffer = screen_frame_buffer,
		});

		app.world_camera = try app.world.newEntity(OrthoCamera{
			.projection_scale = glm.Vec2{ .x = 1.0/world_width, .y = 1.0/world_height },
		});

		return app;
	}

	pub fn deinit(self: *App) void {
		self.world.deinit();
		self.render_allocator.deinit();
	}

	pub fn update(app: *App, _: u64) void {
		// const f_dt: f32 = @floatFromInt(dt);
		// app.fps_window[app.fps_window_index] = 1e9 / f_dt;
		// app.fps_window_index = (app.fps_window_index + 1) % app.fps_window.len;
		//
		// var sum: f32 = 0;
		// for (app.fps_window) |frames| { sum += frames; }
		// std.debug.print("{d}\n", .{sum/app.fps_window.len});

		app.pollEvents() catch unreachable;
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
					var hover_query_list = try app.world.queryIds(systems.HoveredQuery, null);
					defer hover_query_list.deinit();
					for (hover_query_list.items) |id| {
						if (app.world.getComponent(id, *App.RenderNode, "render_node")) |render_node| {
							app.render_list.remove(render_node.*);
							app.render_allocator.destroy(render_node.*);
						}

						_ = app.world.remove(id);
					}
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

	pub fn screenToCamera(app: *App, camera: EntityID, screen_point: glm.Vec2) glm.Vec2 {
		var point4 = glm.Vec4{
			.x = 2 * screen_point.x / @as(f32, @floatFromInt(app.window.width)) - 1,
			.y = 1 - 2 * screen_point.y / @as(f32, @floatFromInt(app.window.height)),
			.z = 0, .w = 1,
		};

		app.world.getComponent(camera, glm.Mat4, "inverse_view_projection_matrix").?.mul4x1With(&point4);
		return point4.vec2();
	}
};

