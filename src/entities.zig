const std = @import("std");

const App = @import("app/index.zig").App;
const EntityID = @import("ecs/world.zig").EntityID;
const primitives = @import("gl/primitives.zig");
const geometry_module = @import("gl/geometry.zig");
const glm = @import("glm/index.zig");
const shader_map = @import("main.zig").shader_map;

const Node = @import("app/node.zig").Node;
const Link = @import("app/link.zig").Link;

pub fn createNode(app: *App) !EntityID {
    const node_node_ptr: *App.NodeNode = try app.node_node_allocator.create();
    errdefer app.node_node_allocator.destroy(node_node_ptr);
    node_node_ptr.* = .{ .data = .{
        .ptr = node_node_ptr,
    } };

    app.nodes.append(node_node_ptr);
    errdefer app.nodes.remove(node_node_ptr);

	const circle_geometry = app.geometry_map.get("circle") orelse return error.MissingGeometry;
	const default_shader = app.shader_map.get("default") orelse return error.MissingShader;

	const node = try app.world.newEntity(.{
        .node = &node_node_ptr.data,
		.holdable = {},
        .selectable = {},

		.collides = {},
		.collision_local_radius_sq = @as(f32, 0.25),

		.camera = app.world_camera,
		.color = glm.Vec3.blue,
		.geometry = circle_geometry,
		.primitive_type = primitives.circle.type,
		.shader = default_shader,

		.translate = try app.screenToCamera(app.world_camera, app.mouse),
		.rotate = @as(f32, 0),
		.scale = glm.Vec2.one,
        .local_translate = glm.Vec2.zero,
		.transform = glm.Mat4.identity,
		.inverse_transform = glm.Mat4.identity,
		.update_transform = {},
	});
    errdefer _ = app.world.remove(node);

    try app.prependRenderNode(node);

    return node;
}

pub fn createLink(app: *App, start_id: EntityID) !void {
    if (app.active_link) |active_link| {
        _ = active_link;
        return;
    }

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

	const square_geometry = app.geometry_map.get("square") orelse return error.MissingGeometry;
	const arrow_geometry = app.geometry_map.get("arrow") orelse return error.MissingGeometry;
	const default_shader = app.shader_map.get("default") orelse return error.MissingShader;

	const link_stroke_id = try app.world.newEntity(.{
        .link = link_ptr,
        .update_link = {},
        .node_a = @as(?EntityID, start_id),
        .node_b = @as(?EntityID, null),

		.camera = app.world_camera,
		.color = glm.Vec3.green,
		.geometry = square_geometry,
		.primitive_type = primitives.square.type,
		.shader = default_shader,

		.local_translate = glm.Vec2.zero,
		.translate = glm.Vec2.zero,
		.rotate = @as(f32, 0),
		.scale = glm.Vec2.one,
		.transform = glm.Mat4.identity,
		.inverse_transform = glm.Mat4.identity,
		.update_transform = {},
	});
    link_ptr.id = link_stroke_id;
    app.active_link = link_stroke_id;

    const arrow_a_id = try app.world.newEntity(.{
		.camera = app.world_camera,
		.color = glm.Vec3.green,
		.geometry = arrow_geometry,
		.primitive_type = primitives.arrow.type,
		.shader = default_shader,

		.local_translate = glm.Vec2.zero,
		.translate = glm.Vec2.zero,
		.rotate = @as(f32, 0),
		.scale = glm.Vec2.one,
		.transform = glm.Mat4.identity,
		.inverse_transform = glm.Mat4.identity,
		.update_transform = {},
    });

    const arrow_b_id = try app.world.newEntity(.{
		.camera = app.world_camera,
		.color = glm.Vec3.green,
		.geometry = arrow_geometry,
		.primitive_type = primitives.arrow.type,
		.shader = default_shader,

		.translate = glm.Vec2.zero,
		.rotate = @as(f32, 0),
		.scale = glm.Vec2.one,
		.local_translate = glm.Vec2.zero,
		.transform = glm.Mat4.identity,
		.inverse_transform = glm.Mat4.identity,
		.update_transform = {},
    });

    errdefer {
        _ = app.world.remove(link_stroke_id);
        _ = app.world.remove(arrow_a_id);
        _ = app.world.remove(arrow_b_id);
        app.active_link = null;
    }

    try app.world.setComponent(link_stroke_id, "arrow_a", arrow_a_id);
    try app.world.setComponent(link_stroke_id, "arrow_b", arrow_b_id);

    try app.appendRenderNode(arrow_a_id);
    try app.appendRenderNode(arrow_b_id);
    try app.appendRenderNode(link_stroke_id);
}

pub fn createSquare(app: *App, local_translate: glm.Vec2, translate: glm.Vec2, color: glm.Vec3) !void {
	const square_geometry = app.geometry_map.get("square") orelse return;
	const default_shader = app.shader_map.get("default") orelse return;

	const square = app.world.newEntity(.{
		.geometry = square_geometry,
		.shader = default_shader,

		.translate = translate,
        .rotate = @as(f32, 0),
		.scale = glm.Vec2{ .x = 10, .y = 10 },
		.local_translate = local_translate,
		.transform = glm.Mat4.identity,
		.inverse_transform = glm.Mat4.identity,
		.update_transform = {},

		.camera = app.screen_camera,
		.color = color,
		.primitive_type = primitives.square.type,
	}) catch return;
    errdefer _ = app.world.remove(square);

    try app.prependRenderNode(square);
}

pub fn createShape(app: *App, primitive: primitives.Primitive, translate: glm.Vec2, color: glm.Vec3) !void {
    const geometry = try geometry_module.createGeometry(app.world.allocator, primitive);
    errdefer geometry.deinit(app.world.allocator);

	const default_shader = app.shader_map.get("default")
        orelse return error.MissingShader;

	const shape = try app.world.newEntity(.{
		.camera = app.world_camera,
		.color = color,
		.geometry = geometry,
		.primitive_type = primitive.type,
		.shader = default_shader,

		.translate = translate,
        .rotate = @as(f32, 0),
		.scale = glm.Vec2{ .x = 1, .y = 1 },
		.local_translate = glm.Vec2.zero,
		.transform = glm.Mat4.identity,
		.inverse_transform = glm.Mat4.identity,
		.update_transform = {},

	});
    errdefer _ = app.world.remove(shape);

    try app.prependRenderNode(shape);
}
