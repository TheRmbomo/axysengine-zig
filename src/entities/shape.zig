const std = @import("std");

const graphics = @import("../graphics/index.zig");

const App = @import("../app/App.zig");

pub fn createShape(app: *App, primitive: graphics.Primitive, translate: graphics.Vec2, color: graphics.Vec3) !void {
    const default_shader = app.shader_map.get("default").?;

    var geometry = try graphics.Geometry.create(app.allocator);
    errdefer geometry.destroy(app.allocator);

    try geometry.loadPrimitive(primitive);

    const id = try app.world.newEntity(.{
        .camera = app.world_camera,
        .color = color,
        .geometry = geometry,
        .shader = default_shader,

        .translate = translate.vec3(app.newDepth()),
        .rotate = @as(f32, 0),
        .scale = graphics.Vec2{ .x = 1, .y = 1 },
        .local_translate = graphics.Vec2.zero,
        .transform = graphics.Mat4.identity,
        .inverse_transform = graphics.Mat4.identity,
        .update_transform = {},
    });
    errdefer _ = app.remove(id);

    try app.prependRenderNode(id);
}
