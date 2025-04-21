const std = @import("std");

const gl = @import("gl");

const index = @import("./index.zig");
const App = index.app.App;
const EntityID = index.ecs.EntityID;
const glm = index.glm;
const createText = index.gl.createText;

pub fn createNode(app: *App) !EntityID {
    const circle_geometry = app.geometry_map.get("circle")
        orelse return error.MissingGeometry;

    // const square_geometry = app.geometry_map.get("square")
    //        orelse return error.MissingGeometry;

    const default_shader = app.shader_map.get("default")
        orelse return error.MissingShader;

    const selection_geometry = app.geometry_map.get("circle_selection")
        orelse return error.MissingGeometry;

    // const texture_shader = app.shader_map.get("texture")
    //        orelse return error.MissingShader;

    // const font = app.font_map.get("default")
    //     orelse return error.MissingFont;

    const node_node_ptr: *App.NodeNode = try app.node_node_allocator.create();
    errdefer app.node_node_allocator.destroy(node_node_ptr);
    node_node_ptr.* = .{ .data = .{
        .ptr = node_node_ptr,
    } };

    app.nodes.append(node_node_ptr);
    errdefer app.nodes.remove(node_node_ptr);

    // const text = try createText(font, "hello world", .{ .r = 0xFF, .g = 0x00, .b = 0x00 });

    const node_translate = (try app.screenToCamera(app.world_camera, app.mouse)).vec3(app.newDepth());

    const node_id = try app.world.newEntity(.{
        .node = &node_node_ptr.data,
        .collides = {},
        .collision_local_radius_sq = @as(f32, 0.25),
        .selectable = {},
        .selection_geometry = selection_geometry,
        .linkable = {},
        .holdable = {},
        // .text = text.surface,
        // .texture = text.texture,

        .camera = app.world_camera,
        .color = glm.Vec3.blue,
        .geometry = circle_geometry,
        .shader = default_shader,

        .translate = node_translate,
        .rotate = @as(f32, 0),
        .scale = glm.Vec2.one,
        .local_translate = glm.Vec2.zero,
        .transform = glm.Mat4.identity,
        .inverse_transform = glm.Mat4.identity,
        .update_transform = {},
    });
    errdefer _ = app.remove(node_id);

    // const text_id = try app.world.newEntity(.{
    //     .camera = app.world_camera,
    //     .geometry = square_geometry,
    //     .text = text,
    //     .texture = texture,
    //     .shader = texture_shader,
    //
    //     .translate = node_translate,
    //     .rotate = @as(f32, 0),
    //     .scale = glm.Vec2{
    //         .x = text_factor * text_aspect,
    //         .y = -text_factor,
    //     },
    //     .local_translate = glm.Vec2.zero,
    //     .transform = glm.Mat4.identity,
    //     .inverse_transform = glm.Mat4.identity,
    //     .update_transform = {},
    // });
    // errdefer _ = app.remove(text_id);

    // try app.prependTransparentRenderNode(text_id);
    try app.prependRenderNode(node_id);

    return node_id;
}
