const std = @import("std");

const gl = @import("gl");

const index = @import("index.zig");
const graphics = @import("../graphics/index.zig");

const App = @import("../app/App.zig");

pub fn createText(
    app: *App,
    translate: graphics.Vec2, scale: graphics.Vec2,
    texture: graphics.Texture
) !void {
    const shader = app.shader_map.get("texture").?;
    const square_geometry = app.geometry_map.get("square").?;
    const selection_geometry = app.geometry_map.get("square_selection").?;

    const id = try app.world.newEntity(.{
        .collides = {},
        .collision_local_radius_sq = @as(f32, 0.5),
        .collision_point_fn = &index.squareCollision,
        .selectable = {},
        .selection_geometry = selection_geometry,

        .camera = app.world_camera,
        .geometry = square_geometry,
        .shader = shader,
        .texture = texture,

        .translate = translate.vec3(app.newDepth()),
        .rotate = @as(f32, 0),
        .scale = scale,
        .local_translate = graphics.Vec2.zero,
        .transform = graphics.Mat4.identity,
        .inverse_transform = graphics.Mat4.identity,
        .update_transform = {},
    });
    errdefer _ = app.remove(id);

    try app.prependTransparentRenderNode(id);
}
