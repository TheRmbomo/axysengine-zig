const std = @import("std");

const gl = @import("gl");
const sdl = @import("sdl2");

const World = @import("../ecs/world.zig").World;
const EntityID = @import("../ecs/world.zig").EntityID;
const Geometry = @import("../gl/geometry.zig").Geometry;
const Shader = @import("../gl/shader.zig").Shader;
const createGeometry = @import("../gl/geometry.zig").createGeometry;
const Primitive = @import("../gl/primitives.zig").Primitive;
const glm = @import("../glm/index.zig");
const systems = @import("../systems/index.zig");

const node_module = @import("node.zig");
const link_module = @import("link.zig");

pub const Window = struct{
	width: i32,
	height: i32,
	sdl_id: sdl.Window,
};

pub const OrthoCamera = struct{
	translate: glm.Vec2 = .zero,
    rotate: f32 = 0,
	scale: glm.Vec2 = .one,
    local_translate: glm.Vec2 = .zero,
	transform: glm.Mat4 = .identity,
	inverse_transform: glm.Mat4 = .identity,
	update_transform: void = {},

	projection_scale: glm.Vec2,
	view_projection_matrix: glm.Mat4 = .identity,
	inverse_view_projection_matrix: glm.Mat4 = .identity,
	update_projection: void = {},
};

// const HandlerErrs = error{OutOfMemory};
const HandlerErrs = anyerror;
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
    zoom: i8 = 0,
	world_camera: EntityID,

	render_allocator: std.heap.MemoryPool(RenderNode),
	render_list: std.DoublyLinkedList(u64) = .{},

    geometry_map: std.StringHashMapUnmanaged(Geometry) = .empty,
    shader_map: std.StringHashMapUnmanaged(Shader) = .empty,

	mouse: glm.Vec2,
	mouse_last_pressed_left: ?LastPressed = null,
	mouse_last_pressed_right: ?LastPressed = null,
	mouse_dragging_left: bool = false,
	mouse_dragging_right: bool = false,

    hovered: ?EntityID = null,

    node_node_allocator: std.heap.MemoryPool(NodeNode),
    nodes: std.DoublyLinkedList(node_module.Node),

    link_end_node_allocator: std.heap.MemoryPool(LinkEndNode),
    link_allocator: std.heap.MemoryPool(link_module.Link),
    active_link: ?EntityID = null,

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
	pub const NodeNode = std.DoublyLinkedList(node_module.Node).Node;
	pub const LinkEndNode = std.DoublyLinkedList(link_module.LinkEnd).Node;
    pub const LinkPtr = *align(std.heap.MemoryPool(link_module.Link).item_alignment) link_module.Link;

	pub fn init(allocator: std.mem.Allocator, window: Window) !App {
		const aspect = @as(f32, @floatFromInt(window.width))/@as(f32, @floatFromInt(window.height));
		const world_height = 2.5;
		const world_width = aspect * world_height;

        const node_node_allocator: std.heap.MemoryPool(NodeNode) = .init(allocator);
        const link_end_node_allocator: std.heap.MemoryPool(LinkEndNode) = .init(allocator);
        const link_allocator: std.heap.MemoryPool(link_module.Link) = .init(allocator);

		var app = App{
			.world = try .init(allocator),
			.mouse = .zero,
			.window = window,
			.screen_camera = undefined,
			.world_camera = undefined,
			.render_allocator = .init(allocator),

            .node_node_allocator = node_node_allocator,
            .nodes = .{},

            .link_end_node_allocator = link_end_node_allocator,
            .link_allocator = link_allocator,
		};

		app.screen_camera = try app.world.newEntity(OrthoCamera{
			.translate = .{
				.x = -@as(f32, @floatFromInt(window.width)) / 2.0,
				.y = @as(f32, @floatFromInt(window.height)) / 2.0,
			},
			.scale = .{ .x = 1, .y = -1 },

			.projection_scale = glm.Vec2{
				.x = 2.0/@as(f32, @floatFromInt(window.width)),
				.y = 2.0/@as(f32, @floatFromInt(window.height)),
            },
		});

		app.world_camera = try app.world.newEntity(OrthoCamera{
			.projection_scale = glm.Vec2{ .x = 1.0/world_width, .y = 1.0/world_height },
		});

		return app;
	}

	pub fn deinit(app: *App) void {
		app.world.deinit();
		app.render_allocator.deinit();

        var geometry_iter = app.geometry_map.valueIterator();
        while (geometry_iter.next()) |geometry| {
            geometry.deinit(app.world.allocator);
        }

        app.geometry_map.deinit(app.world.allocator);
        app.shader_map.deinit(app.world.allocator);
        app.node_node_allocator.deinit();
        app.link_end_node_allocator.deinit();
        app.link_allocator.deinit();
	}

    pub fn registerShader(app: *App, key: []const u8, shader: Shader) !void {
        try app.shader_map.put(app.world.allocator, key, shader);
    }

    pub fn registerGeometry(app: *App, key: []const u8, primitive: Primitive) !Geometry {
        const geometry = try createGeometry(app.world.allocator, primitive);
        try app.geometry_map.put(app.world.allocator, key, geometry);
        return geometry;
    }

	pub fn update(app: *App, _: u64) void {
		// const f_dt: f32 = @floatFromInt(dt);
		// app.fps_window[app.fps_window_index] = 1e9 / f_dt;
		// app.fps_window_index = (app.fps_window_index + 1) % app.fps_window.len;
		//
		// var sum: f32 = 0;
		// for (app.fps_window) |frames| { sum += frames; }
		// std.debug.print("{d}\n", .{sum/app.fps_window.len});

		app.pollEvents() catch |e| {
            std.debug.print("{any}\n", .{e});
            return;
        };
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
					// var hover_query_list = try app.world.queryIds(systems.HoveredQuery, null);
					// defer hover_query_list.deinit();
					// for (hover_query_list.items) |id| {
                    if (app.hovered) |id| {
                        app.remove(id);
                        app.hovered = null;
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

                if (app.active_link) |active_link| {
                    try app.world.setFlag(active_link, "update_link");
                }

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

            .mouse_wheel => |event| {
                const d_y: i8 = @truncate(if (event.direction == .flipped) -event.delta_y else event.delta_y);
                if (app.zoom + d_y < -10 or app.zoom + d_y > 20) return;

                app.zoom += d_y;

                const mouse_world = try app.screenToCamera(app.world_camera, app.mouse);

                const i_aspect = @as(f32, @floatFromInt(app.window.height))/@as(f32, @floatFromInt(app.window.width));
                const sensitivity = 0.5;
                const i_world_height = 1.0/(2.5 * @exp(@as(f32, @floatFromInt(-app.zoom)) * sensitivity));
                const i_world_width = i_aspect * i_world_height;

                try app.world.setComponent(app.world_camera, "projection_scale", glm.Vec2{
                    .x = i_world_width,
                    .y = i_world_height,
                });

                try app.world.setFlag(app.world_camera, "update_projection");
                try systems.updateCamera(app, app.world_camera);

                var mouse_offset = try app.screenToCamera(app.world_camera, app.mouse);
                mouse_offset.subWith(&mouse_world);

                const camera_translate = app.world.getComponent(app.world_camera, glm.Vec2, "translate")
                    orelse return error.InvalidCamera;

                camera_translate.*.addWith(&mouse_offset);
                try app.world.setFlag(app.world_camera, "update_transform");
                try app.world.setFlag(app.world_camera, "update_projection");
            },

			.audio_device_added,
			.audio_device_removed,
			.key_map_changed,
			.window,
			=> {},

			else => std.debug.print("{any}\n", .{ev}),
		};
	}

    pub fn remove(app: *App, id: EntityID) void {
        if (app.world.getComponent(id, *node_module.Node, "node")) |node| {
            var maybe_link_end_node = node.*.links.first;
            while (maybe_link_end_node) |link_end_node| {
                maybe_link_end_node = link_end_node.next;
                app.remove(link_end_node.data.link.id);
            }

            app.nodes.remove(node.*.ptr);
            app.node_node_allocator.destroy(node.*.ptr);
        }

        if (app.world.getComponent(id, LinkPtr, "link")) |link_ptr| {
            const link = link_ptr.*;
            if (app.world.matchComponents(link.id, struct{
                arrow_a: *EntityID,
                arrow_b: *EntityID,
            })) |data| {
                const arrow_a = data.arrow_a.*;
                const arrow_b = data.arrow_b.*;
                app.remove(arrow_a);
                app.remove(arrow_b);
            }
            link.destroy(&app.link_end_node_allocator, &app.link_allocator);
        }

        if (app.world.getComponent(id, *App.RenderNode, "render_node")) |render_node| {
            app.render_list.remove(render_node.*);
            app.render_allocator.destroy(render_node.*);
        }

        _ = app.world.remove(id);
    }

	pub fn screenToCamera(app: *App, camera: EntityID, screen_point: glm.Vec2) !glm.Vec2 {
		var point4 = glm.Vec4{
			.x = 2 * screen_point.x / @as(f32, @floatFromInt(app.window.width)) - 1,
			.y = 1 - 2 * screen_point.y / @as(f32, @floatFromInt(app.window.height)),
			.z = 0, .w = 1,
		};

        const ivpm = app.world.getComponent(camera, glm.Mat4, "inverse_view_projection_matrix")
            orelse return error.InvalidCamera;

        ivpm.mul4x1With(&point4);
		return point4.vec2();
	}

    pub fn prependRenderNode(app: *App, id: EntityID) !void {
        const render_node: *App.RenderNode = try app.render_allocator.create();
        try app.world.setComponent(id, "render_node", render_node);
        render_node.* = .{ .data = id };
        app.render_list.prepend(render_node);
    }

    pub fn appendRenderNode(app: *App, id: EntityID) !void {
        const render_node: *App.RenderNode = try app.render_allocator.create();
        try app.world.setComponent(id, "render_node", render_node);
        render_node.* = .{ .data = id };
        app.render_list.append(render_node);
    }
};

