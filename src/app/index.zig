const std = @import("std");
const Allocator = std.mem.Allocator;

const gl = @import("gl");
const sdl = @import("sdl2");

const World = @import("../ecs/world.zig").World;
const EntityID = @import("../ecs/world.zig").EntityID;
const Geometry = @import("../gl/geometry.zig").Geometry;
const createGeometry = @import("../gl/geometry.zig").createGeometry;
const Primitive = @import("../gl/index.zig").primitives.Primitive;
const shd = @import("../gl/shader.zig");
const text = @import("../gl/text.zig");
const Shader = @import("../gl/shader.zig").Shader;
const glm = @import("../glm/index.zig");
const systems = @import("../systems/index.zig");
pub const Link = @import("Link.zig");
pub const Node = @import("Node.zig");

const Rope = @import("../Rope.zig");

pub const Window = struct{
    width: i32,
    height: i32,
    sdl_id: sdl.Window,
};

pub const OrthoCamera = struct{
    translate: glm.Vec3 = .zero,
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
    allocator: Allocator,
    world: World,

    window: Window,
    screen_camera: EntityID,
    zoom: i8 = 0,
    world_camera: EntityID,

    // Anything outside [1,-1] is out of range
    depth: f32 = 1,
    render_allocator: std.heap.MemoryPool(RenderNode),
    render_list: std.DoublyLinkedList(u64) = .{},
    transparency_sentinel: *RenderNode,

    shader_map: std.StringHashMapUnmanaged(Shader) = .empty,
    geometry_map: std.StringHashMapUnmanaged(Geometry) = .empty,
    font_map: std.StringHashMapUnmanaged(sdl.ttf.Font) = .empty,

    mouse: glm.Vec2,
    mouse_last_pressed_left: ?LastPressed = null,
    mouse_last_pressed_right: ?LastPressed = null,
    mouse_dragging_left: bool = false,
    mouse_dragging_right: bool = false,

    hovered: ?EntityID = null,
    input_focused: ?EntityID = null,

    node_node_allocator: std.heap.MemoryPool(NodeNode),
    nodes: std.DoublyLinkedList(Node),

    link_end_node_allocator: std.heap.MemoryPool(LinkEndNode),
    link_allocator: std.heap.MemoryPool(Link),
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
    pub const NodeNode = std.DoublyLinkedList(Node).Node;
    pub const LinkEndNode = std.DoublyLinkedList(Link.LinkEnd).Node;
    pub const LinkPtr = *align(std.heap.MemoryPool(Link).item_alignment) Link;

    pub fn init(allocator: std.mem.Allocator, window: Window) !App {
        const aspect = @as(f32, @floatFromInt(window.width))/@as(f32, @floatFromInt(window.height));
        const world_height = 2.5;
        const world_width = aspect * world_height;

        const node_node_allocator: std.heap.MemoryPool(NodeNode) = .init(allocator);
        const link_end_node_allocator: std.heap.MemoryPool(LinkEndNode) = .init(allocator);
        const link_allocator: std.heap.MemoryPool(Link) = .init(allocator);

        var app = App{
            .allocator = allocator,
            .world = try .init(allocator),
            .mouse = .zero,
            .window = window,
            .screen_camera = undefined,
            .world_camera = undefined,
            .render_allocator = .init(allocator),
            .transparency_sentinel = undefined,

            .node_node_allocator = node_node_allocator,
            .nodes = .{},

            .link_end_node_allocator = link_end_node_allocator,
            .link_allocator = link_allocator,
        };

        app.screen_camera = try app.world.newEntity(OrthoCamera{
            .translate = .{
                .x = -@as(f32, @floatFromInt(window.width))/2.0,
                .y = @as(f32, @floatFromInt(window.height))/2.0,
                .z = 0,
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

        const transparency_sentinel_render_node: *App.RenderNode = try app.render_allocator.create();
        const transparency_sentinel = try app.world.newEntity(.{
            .render_node = transparency_sentinel_render_node,
        });
        transparency_sentinel_render_node.* = .{ .data = transparency_sentinel };
        app.render_list.append(transparency_sentinel_render_node);
        app.transparency_sentinel = transparency_sentinel_render_node;

        return app;
    }

    pub fn registerShader(app: *App, key: []const u8, shader: Shader) !void {
        try app.shader_map.put(app.allocator, key, shader);
    }

    pub fn registerGeometry(app: *App, key: []const u8, primitive: Primitive) !void {
        const geometry = try createGeometry(app.allocator, primitive);
        try app.geometry_map.put(app.allocator, key, geometry);
    }

    pub fn registerFont(app: *App, key: []const u8, comptime file: [:0]const u8, size: usize) !void {
        const font = try sdl.ttf.openFont(file, @intCast(size));
        try app.font_map.put(app.allocator, key, font);
    }

    pub fn deinit(app: *App) void {
        app.world.deinit();
        app.render_allocator.deinit();

        var geometry_iter = app.geometry_map.valueIterator();
        while (geometry_iter.next()) |geometry| {
            geometry.deinit(app.allocator);
        }

        app.geometry_map.deinit(app.allocator);
        app.shader_map.deinit(app.allocator);
        app.font_map.deinit(app.allocator);
        app.node_node_allocator.deinit();
        app.link_end_node_allocator.deinit();
        app.link_allocator.deinit();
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
                    if (app.active_link) |active_link| {
                        app.remove(active_link);
                        app.active_link = null;
                        return;
                    }

                    if (app.input_focused) |focused| {
                        app.world.unsetFlag(focused, "focused") catch {};
                        app.input_focused = null;
                        return;
                    }

                    const selections = app.world.queryIds(struct{selected: void}, null) catch return;
                    defer selections.deinit();
                    if (selections.items.len > 0) {
                        for (selections.items) |id| app.world.unsetFlag(id, "selected") catch {};
                        return;
                    }

                    app.running = false;
                    return;
                }

                if (app.input_focused) |_| {
                    return;
                }

                if (key.keycode == sdl.Keycode.d) {
                    if (app.hovered) |id| {
                        app.hovered = null;
                        if (app.input_focused == id) app.input_focused = null;
                        app.remove(id);
                    }
                }
            },
            .key_up => |_| {},

            .text_input => |e| {
                if (app.input_focused) |input_focused| {
                    const char: []const u8 = e.text[0..1];

                    const text_id = app.world.getComponent(input_focused, EntityID, "text") orelse return;

                    if (app.world.matchComponents(text_id.*, struct{
                        rope: *Rope,
                        font: *sdl.ttf.Font,
                        text_color: *sdl.Color,
                        text: *sdl.Surface,
                        texture: *const gl.Texture,
                        scale: *glm.Vec2,
                    })) |text_entity| {
                        const rope = text_entity.rope;
                        rope.root = try rope.insert(app.allocator, char, rope.root, rope.len());

                        // std.debug.print("rope count {d}\n", .{rope.nodes.count()});

                        const new_text = try rope.printZ(app.allocator);
                        defer app.allocator.free(new_text);

                        const old_surface = text_entity.text.*;
                        const new_text_object = try text.modifyText(
                            text_entity.font.*, new_text, text_entity.text_color.*, text_entity.texture.*,
                        );

                        text_entity.text.* = new_text_object.surface;
                        text_entity.scale.x = new_text_object.aspect * 24.0;
                        old_surface.destroy();

                        app.world.setFlag(text_id.*, "update_transform") catch {};
                    }

                    return;
                }
            },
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

                const camera_translate = app.world.getComponent(app.world_camera, glm.Vec3, "translate")
                    orelse return error.InvalidCamera;

                camera_translate.x += mouse_offset.x;
                camera_translate.y += mouse_offset.y;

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
        if (app.world.getComponent(id, *Node, "node")) |node| {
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
            })) |link_entity| {
                app.remove(link_entity.arrow_a.*);
                app.remove(link_entity.arrow_b.*);
            }

            link.destroy(&app.link_end_node_allocator, &app.link_allocator);
        }

        if (app.world.getComponent(id, sdl.Surface, "text")) |text_surface| text_surface.destroy();
        if (app.world.getComponent(id, gl.Texture, "texture")) |texture| texture.delete();
        if (app.world.getComponent(id, *App.RenderNode, "render_node")) |render_node| app.destroyRenderNode(render_node.*);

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

    pub fn newDepth(app: *App) f32 {
        app.depth -= 4 * std.math.floatEps(f32);

        // Re-normalize depths at 0
        return app.depth;
    }

    pub fn destroyRenderNode(app: *App, node: *App.RenderNode) void {
        app.render_list.remove(node);
        app.render_allocator.destroy(node);
    }

    pub fn prependRenderNode(app: *App, id: EntityID) !void {
        const render_node: *App.RenderNode = try app.render_allocator.create();
        errdefer app.render_allocator.destroy(render_node);

        try app.world.setComponent(id, "render_node", render_node);
        render_node.* = .{ .data = id };
        app.render_list.prepend(render_node);
    }

    pub fn appendRenderNode(app: *App, id: EntityID) !void {
        const render_node: *App.RenderNode = try app.render_allocator.create();
        errdefer app.render_allocator.destroy(render_node);

        try app.world.setComponent(id, "render_node", render_node);
        render_node.* = .{ .data = id };
        app.render_list.insertBefore(app.transparency_sentinel, render_node);
    }

    pub fn prependTransparentRenderNode(app: *App, id: EntityID) !void {
        const render_node: *App.RenderNode = try app.render_allocator.create();
        errdefer app.render_allocator.destroy(render_node);

        try app.world.setComponent(id, "render_node", render_node);
        render_node.* = .{ .data = id };
        app.render_list.insertAfter(app.transparency_sentinel, render_node);
    }

    pub fn appendTransparentRenderNode(app: *App, id: EntityID) !void {
        const render_node: *App.RenderNode = try app.render_allocator.create();
        errdefer app.render_allocator.destroy(render_node);

        try app.world.setComponent(id, "render_node", render_node);
        render_node.* = .{ .data = id };
        app.render_list.append(render_node);
    }
};

