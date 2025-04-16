const std = @import("std");

const gl = @import("gl");

const index = @import("./index.zig");
const App = index.app.App;
const EntityID = index.ecs.EntityID;
const glm = index.glm;
const createGeometry = index.gl.createGeometry;
const Primitive = index.gl.primitives.Primitive;

pub fn createText(
    app: *App, primitive: Primitive,
    translate: glm.Vec2, scale: glm.Vec2,
    texture: gl.Texture
) !void {
    const shader = app.shader_map.get("texture")
        orelse return error.MissingShader;

    const geometry = try createGeometry(app.allocator, primitive);
    errdefer geometry.deinit(app.allocator);

    const id = try app.world.newEntity(.{
        .camera = app.world_camera,
        .geometry = geometry,
        .texture = texture,
        .shader = shader,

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
