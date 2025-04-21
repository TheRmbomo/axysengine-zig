const std = @import("std");

const gl = @import("gl");

const index = @import("./index.zig");
const App = index.app.App;
const EntityID = index.ecs.EntityID;
const glm = index.glm;
const createGeometry = index.gl.createGeometry;
const Primitive = index.gl.primitives.Primitive;

pub fn createText(
    app: *App,
    translate: glm.Vec2, scale: glm.Vec2,
    texture: gl.Texture
) !void {
    const shader = app.shader_map.get("texture")
        orelse return error.MissingShader;

    const square_geometry = app.geometry_map.get("square")
        orelse return error.MissingGeometry;

    const selection_geometry = app.geometry_map.get("square_selection")
        orelse return error.MissingGeometry;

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
        .local_translate = glm.Vec2.zero,
        .transform = glm.Mat4.identity,
        .inverse_transform = glm.Mat4.identity,
        .update_transform = {},
    });
    errdefer _ = app.remove(id);

    try app.prependTransparentRenderNode(id);
}
