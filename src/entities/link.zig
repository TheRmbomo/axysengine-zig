const std = @import("std");

const gl = @import("gl");

const index = @import("./index.zig");
const App = index.app.App;
const Node = index.app.Node;
const EntityID = index.ecs.EntityID;
const glm = index.glm;

pub fn createActiveLink(app: *App, start_id: EntityID) !void {
    if (app.active_link) |_| return;

    const square_geometry = app.geometry_map.get("square")
        orelse return error.MissingGeometry;

    const arrow_geometry = app.geometry_map.get("arrow")
        orelse return error.MissingGeometry;

    const default_shader = app.shader_map.get("default")
        orelse return error.MissingShader;

    const link_ptr: App.LinkPtr = try app.link_allocator.create();
    errdefer app.link_allocator.destroy(link_ptr);
    link_ptr.* = .{
        .id = undefined,
    };

    const start_link: *App.LinkEndNode = try app.link_end_node_allocator.create();
    errdefer app.link_end_node_allocator.destroy(start_link);
    start_link.* = .{ .data = .{
        .type = .out,
        .link = link_ptr,
        .node = undefined,
    } };

    link_ptr.end_a = start_link;

    const start_node = node: {
        const node = app.world.getComponent(start_id, *Node, "node")
            orelse return error.InvalidNode;
        break :node node.*;
    };

    start_link.data.node = start_node;
    start_node.links.append(start_link);
    errdefer start_node.links.remove(start_link);

    const link_stroke_id = try app.world.newEntity(.{
        .link = link_ptr,
        .update_link = {},
        .node_a = @as(?EntityID, start_id),
        .node_b = @as(?EntityID, null),

        .camera = app.world_camera,
        .color = glm.Vec3.green,
        .geometry = square_geometry,
        .shader = default_shader,

        .translate = glm.Vec3{ .x = 0, .y = 0, .z = app.newDepth() },
        .rotate = @as(f32, 0),
        .scale = glm.Vec2.one,
        .local_translate = glm.Vec2.zero,
        .transform = glm.Mat4.identity,
        .inverse_transform = glm.Mat4.identity,
        .update_transform = {},
    });
    app.active_link = link_stroke_id;
    link_ptr.id = link_stroke_id;
    errdefer {
        _ = app.remove(link_stroke_id);
        app.active_link = null;
    }

    const arrow_a_id = try app.world.newEntity(.{
        .camera = app.world_camera,
        .color = glm.Vec3.green,
        .geometry = arrow_geometry,
        .shader = default_shader,

        .translate = glm.Vec3{ .x = 0, .y = 0, .z = app.newDepth() },
        .rotate = @as(f32, 0),
        .scale = glm.Vec2.one,
        .local_translate = glm.Vec2.zero,
        .transform = glm.Mat4.identity,
        .inverse_transform = glm.Mat4.identity,
        .update_transform = {},
    });
    errdefer _ = app.remove(arrow_a_id);

    const arrow_b_id = try app.world.newEntity(.{
        .camera = app.world_camera,
        .color = glm.Vec3.green,
        .geometry = arrow_geometry,
        .shader = default_shader,

        .translate = glm.Vec3{ .x = 0, .y = 0, .z = app.newDepth() },
        .rotate = @as(f32, 0),
        .scale = glm.Vec2.one,
        .local_translate = glm.Vec2.zero,
        .transform = glm.Mat4.identity,
        .inverse_transform = glm.Mat4.identity,
        .update_transform = {},
    });
    errdefer _ = app.remove(arrow_b_id);

    try app.world.setComponent(link_stroke_id, "arrow_a", arrow_a_id);
    try app.world.setComponent(link_stroke_id, "arrow_b", arrow_b_id);

    try app.appendRenderNode(arrow_a_id);
    try app.appendRenderNode(arrow_b_id);
    try app.appendRenderNode(link_stroke_id);
}
