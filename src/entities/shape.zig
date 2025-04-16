const std = @import("std");

const index = @import("./index.zig");
const App = index.app.App;
const EntityID = index.ecs.EntityID;
const glm = index.glm;
const createGeometry = index.gl.createGeometry;
const Primitive = index.gl.primitives.Primitive;

pub fn createShape(app: *App, primitive: Primitive, translate: glm.Vec2, color: glm.Vec3) !void {
    const default_shader = app.shader_map.get("default")
        orelse return error.MissingShader;

    const geometry = try createGeometry(app.allocator, primitive);
    errdefer geometry.deinit(app.allocator);

    const id = try app.world.newEntity(.{
        .camera = app.world_camera,
        .color = color,
        .geometry = geometry,
        .shader = default_shader,

        .translate = translate.vec3(app.newDepth()),
        .rotate = @as(f32, 0),
        .scale = glm.Vec2{ .x = 1, .y = 1 },
        .local_translate = glm.Vec2.zero,
        .transform = glm.Mat4.identity,
        .inverse_transform = glm.Mat4.identity,
        .update_transform = {},
    });
    errdefer _ = app.remove(id);

    try app.prependRenderNode(id);
}
