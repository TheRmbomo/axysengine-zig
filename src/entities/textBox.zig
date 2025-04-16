const std = @import("std");

const index = @import("./index.zig");
const App = index.app.App;
const EntityID = index.ecs.EntityID;
const glm = index.glm;
const createText = index.gl.createText;

const Rope = @import("../rope.zig").Rope;

pub fn createTextBox(app: *App) !void {
    const square_geometry = app.geometry_map.get("square")
        orelse return error.MissingGeometry;

    const selection_geometry = app.geometry_map.get("square_selection")
        orelse return error.MissingGeometry;

    const default_shader = app.shader_map.get("default")
        orelse return error.MissingShader;

    const font = app.font_map.get("default")
        orelse return error.MissingFont;

    const rope = try Rope.init(app.allocator, 64, "test");
    const rope_text = try rope.printZ(app.allocator);

    const text = try createText(font, rope_text, .{ .r = 0xFF, .g = 0x00, .b = 0x00 });

    const side: f32 = 0x180.0;

    const id = try app.world.newEntity(.{
        .text_box = {},
        .blink_offset = @as(u64, 0),
        .collides = {},
        .collision_local_radius_sq = @as(f32, 0.5),
        .collision_point_fn = &squareCollision,
        .selectable = {},
        .selection_geometry = selection_geometry,
        .holdable = {},
        .text = text.surface,
        .texture = text.texture,

        .camera = app.screen_camera,
        .color = glm.Vec3{ .x = 0x.4, .y = 0x.4, .z = 0x.6 },
        .geometry = square_geometry,
        .shader = default_shader,

        .translate = glm.Vec3{ .x = 0x60, .y = 0x60, .z = app.newDepth() },
        .rotate = @as(f32, 0),
        .scale = glm.Vec2{ .x = side, .y = side },
        .local_translate = glm.Vec2{ .x = 0.5, .y = 0.5 },
        .transform = glm.Mat4.identity,
        .inverse_transform = glm.Mat4.identity,
        .update_transform = {},
    });
    errdefer _ = app.remove(id);
    try app.prependRenderNode(id);

    const cursor_id = try app.world.newEntity(.{
        .camera = app.screen_camera,
        .color = glm.Vec3.white,
        .geometry = square_geometry,
        .shader = default_shader,

        .translate = glm.Vec3.zero,
        .rotate = @as(f32, 0),
        .scale = glm.Vec2{ .x = 2, .y = 24 },
        .local_translate = glm.Vec2{ .x = 0.5, .y = 0.5 },
        .transform = glm.Mat4.identity,
        .inverse_transform = glm.Mat4.identity,
        .update_transform = {},
    });
    errdefer _ = app.remove(cursor_id);
    // dont add cursor as a render node. It renders when the text box renders

    try app.world.setComponent(id, "cursor", cursor_id);
}

fn squareCollision(_: *App, _: EntityID, point: glm.Vec2) bool {
    return point.x <= 0.5 and point.x >= -0.5 and point.y <= 0.5 and point.y >= -0.5;
}
