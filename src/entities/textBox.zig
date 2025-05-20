const std = @import("std");

const sdl = @import("sdl2");

const Rope = @import("../Rope.zig");
const index = @import("./index.zig");
const App = index.app.App;
const Cursor = index.app.Cursor;
const EntityID = index.ecs.EntityID;
const glm = index.glm;
const createText = index.gl.createText;

pub fn createTextBox(app: *App) !void {
    const square_geometry = app.geometry_map.get("square")
        orelse return error.MissingGeometry;

    const selection_geometry = app.geometry_map.get("square_selection")
        orelse return error.MissingGeometry;

    const default_shader = app.shader_map.get("default")
        orelse return error.MissingShader;

    const texture_shader = app.shader_map.get("texture")
        orelse return error.MissingShader;

    const font = app.font_map.get("default")
        orelse return error.MissingFont;

    const rope = try Rope.init(app.allocator, 64, "");
    const rope_text = try rope.printZ(app.allocator);
    defer app.allocator.free(rope_text);

    const side_length: f32 = 0x180.0;

    const id = try app.world.newEntity(.{
        .text_box = {},
        .blink_offset = @as(u64, 0),
        .collides = {},
        .collision_local_radius_sq = @as(f32, 0.5),
        .collision_point_fn = &index.squareCollision,
        .selectable = {},
        .selection_geometry = selection_geometry,
        .holdable = {},

        .camera = app.screen_camera,
        .color = glm.Vec3{ .x = 0x.4, .y = 0x.4, .z = 0x.6 },
        .geometry = square_geometry,
        .shader = default_shader,

        .translate = glm.Vec3{ .x = 0x60, .y = 0x60, .z = app.newDepth() },
        .rotate = @as(f32, 0),
        .scale = glm.Vec2{ .x = side_length, .y = side_length },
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
    errdefer app.world.removeComponent(id, EntityID, "cursor") catch {};

    const text_color = sdl.Color{ .r = 0xFF, .g = 0x00, .b = 0x00 };

    const text_entity_side_length = side_length - 16;

    const maybe_text = try createText(
        font, rope_text, text_color,
        @intFromFloat(text_entity_side_length), @intFromFloat(text_entity_side_length),
    );

    const text_id = try app.world.newEntity(.{
        .rope = rope,
        // logical cursor separate from rendered cursor
        // Expand to multiple selections
        .cursor = Cursor{},
        .font = font,
        .text_color = text_color,

        .camera = app.screen_camera,
        .geometry = square_geometry,
        .shader = texture_shader,

        .translate = glm.Vec3{ .x = 0x60, .y = 0x60, .z = app.newDepth() },
        .rotate = @as(f32, 0),
        .scale = glm.Vec2{ .x = text_entity_side_length, .y = text_entity_side_length },
        .local_translate = glm.Vec2{ .x = 0.5, .y = 0.5 },
        .transform = glm.Mat4.identity,
        .inverse_transform = glm.Mat4.identity,
        .update_transform = {},
    });
    errdefer _ = app.remove(text_id);

    if (maybe_text) |text| {
        // const scale = app.world.getComponent(text_id, glm.Vec2, "scale").?;
        // scale.x = text.aspect * 24;

        try app.world.setComponent(text_id, "text", text.surface);
        try app.world.setComponent(text_id, "texture", text.texture);
    }

    try app.world.setComponent(id, "text", text_id);
    // dont add text as a render node. It renders when the text box renders
}
