const std = @import("std");

const graphics = @import("../graphics/index.zig");

const App = @import("../app/App.zig");

pub fn createSquare(app: *App, local_translate: graphics.Vec2, translate: graphics.Vec2, color: graphics.Vec3) !void {
    const square_geometry = app.geometry_map.get("square").?;
    const default_shader = app.shader_map.get("default").?;

    const id = app.world.newEntity(.{
        .geometry = square_geometry,
        .shader = default_shader,

        .translate = translate.vec3(app.newDepth()),
        .rotate = @as(f32, 0),
        .scale = graphics.Vec2{ .x = 10, .y = 10 },
        .local_translate = local_translate,
        .transform = graphics.Mat4.identity,
        .inverse_transform = graphics.Mat4.identity,
        .update_transform = {},

        .camera = app.screen_camera,
        .color = color,
    }) catch return;
    errdefer _ = app.remove(id);

    try app.prependRenderNode(id);
}
