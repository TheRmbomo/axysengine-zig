const std = @import("std");

const index = @import("./index.zig");
const App = index.app.App;
const EntityID = index.ecs.EntityID;
const glm = index.glm;

pub fn createSquare(app: *App, local_translate: glm.Vec2, translate: glm.Vec2, color: glm.Vec3) !void {
    const square_geometry = app.geometry_map.get("square")
        orelse return error.MissingGeometry;

    const default_shader = app.shader_map.get("default")
        orelse return error.MissingShader;

    const id = app.world.newEntity(.{
        .geometry = square_geometry,
        .shader = default_shader,

        .translate = translate.vec3(app.newDepth()),
        .rotate = @as(f32, 0),
        .scale = glm.Vec2{ .x = 10, .y = 10 },
        .local_translate = local_translate,
        .transform = glm.Mat4.identity,
        .inverse_transform = glm.Mat4.identity,
        .update_transform = {},

        .camera = app.screen_camera,
        .color = color,
    }) catch return;
    errdefer _ = app.remove(id);

    try app.prependRenderNode(id);
}
