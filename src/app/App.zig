const std = @import("std");
const Allocator = std.mem.Allocator;

const gl = @import("gl");
const sdl = @import("sdl2");

const AppModule = @import("index.zig");
const systems = @import("../systems/index.zig");
const graphics = @import("../graphics/index.zig");

const Rope = @import("../rope/Rope.zig");
const World = @import("../ecs/world.zig").World;
const EntityID = @import("../ecs/world.zig").EntityID;

pub const Link = @import("Link.zig");
pub const Node = @import("Node.zig");
pub const Editor = @import("Editor.zig");

const App = @This();

running: bool = true,
allocator: Allocator,
world: World,

window: AppModule.Window,
screen_camera: EntityID,
zoom: i8 = 0,
world_camera: EntityID,

// Anything outside [1,-1] is out of range
depth: f32 = 1,
render_allocator: std.heap.MemoryPool(RenderNode),
render_list: std.DoublyLinkedList(u64) = .{},
transparency_sentinel: *RenderNode,

shader_map: std.StringHashMapUnmanaged(graphics.Shader) = .empty,
geometry_map: std.StringHashMapUnmanaged(graphics.Geometry) = .empty,
font_map: std.StringHashMapUnmanaged(graphics.Font) = .empty,

mouse: graphics.Vec2,
mouse_last_pressed_left: ?AppModule.LastPressed = null,
mouse_last_pressed_right: ?AppModule.LastPressed = null,
mouse_dragging_left: bool = false,
mouse_dragging_right: bool = false,

hovered: ?EntityID = null,
input_focused: ?EntityID = null,
key_map: KeyMap,

node_node_allocator: std.heap.MemoryPool(NodeNode),
nodes: std.DoublyLinkedList(Node),

link_end_node_allocator: std.heap.MemoryPool(LinkEndNode),
link_allocator: std.heap.MemoryPool(Link),
active_link: ?EntityID = null,

onLeftDown: AppModule.MouseButtonHandler = null,
onLeftUp: AppModule.MouseButtonHandler = null,
onLeftCick: AppModule.MouseButtonHandler = null,
onLeftHold: AppModule.MouseButtonHandler = null,
onRightDown: AppModule.MouseButtonHandler = null,
onRightUp: AppModule.MouseButtonHandler = null,
onRightClick: AppModule.MouseButtonHandler = null,
onRightHold: AppModule.MouseButtonHandler = null,

onMouseMove: AppModule.MouseMotionHandler = null,
onLeftDrag: AppModule.MouseMotionHandler = null,
onRightDrag: AppModule.MouseMotionHandler = null,

pub const RenderNode = std.DoublyLinkedList(u64).Node;
pub const NodeNode = std.DoublyLinkedList(Node).Node;
pub const LinkEndNode = std.DoublyLinkedList(Link.LinkEnd).Node;
pub const LinkPtr = *align(std.heap.MemoryPool(Link).item_alignment) Link;

const KeyMap = struct {
    map: std.AutoHashMap(sdl.Keycode, bool),

    pub fn init (allocator: Allocator) @This() { return .{ .map = .init(allocator) }; }
    pub fn deinit (self: *@This()) void { self.map.deinit(); }
                                                 
    pub fn get(self: *const @This(), key: sdl.Keycode) bool {
        return self.map.get(key) orelse false;
    }                                                                                

    pub fn set(self: *@This(), key: sdl.Keycode, value: bool) void {
        self.map.put(key, value) catch {};                                           
    }
};

pub fn init(allocator: std.mem.Allocator, window: AppModule.Window) !App {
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
        .key_map = .init(allocator),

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

    app.screen_camera = try app.world.newEntity(graphics.OrthographicCamera{
        .translate = .{
            .x = -@as(f32, @floatFromInt(window.width))/2.0,
            .y = @as(f32, @floatFromInt(window.height))/2.0,
            .z = 0,
        },
        .scale = .{ .x = 1, .y = -1 },

        .projection_scale = graphics.Vec2{
            .x = 2.0/@as(f32, @floatFromInt(window.width)),
            .y = 2.0/@as(f32, @floatFromInt(window.height)),
        },
        });

    app.world_camera = try app.world.newEntity(graphics.OrthographicCamera{
        .projection_scale = graphics.Vec2{ .x = 1.0/world_width, .y = 1.0/world_height },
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

pub fn registerGeometry(app: *App, key: []const u8) !*graphics.Geometry {
    try app.geometry_map.put(app.allocator, key, try graphics.Geometry.create());
    return app.geometry_map.getPtr(key).?;
}

pub fn registerShader(app: *App, key: []const u8, shader: graphics.Shader) !void {
    try app.shader_map.put(app.allocator, key, shader);
}

pub fn registerFont(app: *App, key: []const u8, comptime file: [:0]const u8, size: usize) !void {
    const font = try graphics.Font.open(file, size);
    try app.font_map.put(app.allocator, key, font);
}

pub fn deinit(app: *App) void {
    var maybe_render_node = app.render_list.first;
    while (maybe_render_node) |render_node| {
        maybe_render_node = render_node.next;
        app.remove(render_node.data);
    }

    app.world.deinit();
    app.render_allocator.deinit();

    var geometry_iter = app.geometry_map.valueIterator();
    while (geometry_iter.next()) |geometry| geometry.destroy();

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
            app.key_map.set(key.keycode, true);

            if (key.keycode == sdl.Keycode.escape) {
                if (app.active_link) |active_link| {
                    app.remove(active_link);
                    app.active_link = null;
                    return;
                }

                if (app.input_focused) |focused| {
                    app.world.unsetFlag(focused, "focused") catch {};
                    app.input_focused = null;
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

            if (app.input_focused) |input_focused| {
                const editor = app.world.getComponent(
                    app.world.getComponent(input_focused, EntityID, "text").?.*,
                    Editor,
                    "editor",
                ).?;

                const ctrl = app.key_map.get(.left_control) or app.key_map.get(.right_control);

                switch (key.keycode) {
                    .@"return",
                    // I don't know what key return_2 is
                    .return_2,
                    .keypad_enter => try editor.insertText(app, input_focused, "\n"),

                    .c => {
                        if (ctrl) {
                            std.debug.print("copy\n", .{});
                        }
                    },
                    .v => {
                        if (ctrl) {
                            const s = (try sdl.Clipboard.get()) orelse &[_]u8{};
                            defer sdl.Clipboard.free(s);
                            try editor.insertText(app, input_focused, s);
                        }
                    },

                    .right => {
                        const text_id = app.world.getComponent(input_focused, EntityID, "text") orelse return;
                        const text_entity = app.world.matchComponents(text_id.*, struct{
                            rope: *Rope,
                            cursor: *AppModule.Cursor,
                        }) orelse return;

                        var index: isize = @intCast(text_entity.cursor.start);
                        index += text_entity.cursor.len;
                        const end: usize = @intCast(@max(0, index));
                        const step: usize = @min(text_entity.rope.len - end, 1);

                        if (!key.modifiers.get(.left_shift) and !key.modifiers.get(.right_shift)) {
                            text_entity.cursor.start = end + step;
                            text_entity.cursor.len = 0;
                        } else {
                            text_entity.cursor.len += @intCast(step);
                        }

                        try editor.updateCursor(app, input_focused);
                    },
                    .left => {
                        const text_id = app.world.getComponent(input_focused, EntityID, "text") orelse return;
                        const text_entity = app.world.matchComponents(text_id.*, struct{
                            rope: *Rope,
                            cursor: *AppModule.Cursor,
                        }) orelse return;

                        var index: isize = @intCast(text_entity.cursor.start);
                        index += text_entity.cursor.len;
                        const end: usize = @intCast(@max(0, index));
                        const step: usize = @min(end, 1);

                        if (!key.modifiers.get(.left_shift) and !key.modifiers.get(.right_shift)) {
                            text_entity.cursor.start = end - step;
                            text_entity.cursor.len = 0;
                        } else {
                            text_entity.cursor.len -= @intCast(step);
                        }

                        try editor.updateCursor(app, input_focused);
                    },
                    .backspace => try editor.backspace(app, input_focused),
                    .delete => try editor.delete(app, input_focused),
                    .home => {
                        const text_id = app.world.getComponent(input_focused, EntityID, "text") orelse return;
                        const text_entity = app.world.matchComponents(text_id.*, struct{
                            rope: *Rope,
                            cursor: *AppModule.Cursor,
                        }) orelse return;
                        text_entity.cursor.start = 0;
                        text_entity.cursor.len = 0;
                        try editor.updateCursor(app, input_focused);
                    },
                    .end => {
                        const text_id = app.world.getComponent(input_focused, EntityID, "text") orelse return;
                        const text_entity = app.world.matchComponents(text_id.*, struct{
                            rope: *Rope,
                            cursor: *AppModule.Cursor,
                        }) orelse return;
                        text_entity.cursor.start = text_entity.rope.len;
                        text_entity.cursor.len = 0;
                        try editor.updateCursor(app, input_focused);
                    },
                    else => {},
                }
                return;
            }

            if (key.keycode == sdl.Keycode.delete) {
                if (app.hovered) |id| {
                    app.hovered = null;
                    if (app.input_focused == id) app.input_focused = null;
                    app.remove(id);
                }
            }
        },
        .key_up => |key| {
            app.key_map.set(key.keycode, false);
        },

        .text_input => |e| {
            if (app.input_focused) |input_focused| {
                const editor = app.world.getComponent(
                    app.world.getComponent(input_focused, EntityID, "text").?.*,
                    Editor,
                    "editor",
                ).?;

                try editor.insertText(app, input_focused, e.text[0..1]);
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

            try app.world.setComponent(app.world_camera, "projection_scale", graphics.Vec2{
                .x = i_world_width,
                .y = i_world_height,
            });

            try app.world.setFlag(app.world_camera, "update_projection");
            try systems.updateCamera(app, app.world_camera);

            var mouse_offset = try app.screenToCamera(app.world_camera, app.mouse);
            mouse_offset.subWith(&mouse_world);

            const camera_translate = app.world.getComponent(app.world_camera, graphics.Vec3, "translate")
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

        if (link.id == app.active_link) {
            app.active_link = null;
        }
        link.destroy(&app.link_end_node_allocator, &app.link_allocator);
    }

    if (app.world.getComponent(id, EntityID, "text")) |text_entity| app.remove(text_entity.*);
    if (app.world.getComponent(id, EntityID, "cursor")) |cursor_entity| app.remove(cursor_entity.*);
    if (app.world.getComponent(id, sdl.Surface, "text")) |text_surface| text_surface.destroy();
    if (app.world.getComponent(id, graphics.Texture, "texture")) |texture| texture.gl.delete();
    if (app.world.getComponent(id, *App.RenderNode, "render_node")) |render_node| app.destroyRenderNode(render_node.*);
    if (app.world.getComponent(id, Rope, "rope")) |rope| rope.deinit(app.allocator);

    _ = app.world.remove(id);
}

pub fn screenToCamera(app: *App, camera: EntityID, screen_point: graphics.Vec2) !graphics.Vec2 {
    var point4 = graphics.Vec4{
        .x = 2 * screen_point.x / @as(f32, @floatFromInt(app.window.width)) - 1,
        .y = 1 - 2 * screen_point.y / @as(f32, @floatFromInt(app.window.height)),
        .z = 0,
        .w = 1,
    };

    const ivpm = app.world.getComponent(camera, graphics.Mat4, "inverse_view_projection_matrix")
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
