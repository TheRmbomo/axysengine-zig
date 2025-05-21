const std = @import("std");

const sdl = @import("sdl2");

const index = @import("index.zig");
const graphics = @import("../graphics/index.zig");

const Rope = @import("../Rope.zig");
const App = @import("../app/App.zig");
const EntityID = @import("../ecs/index.zig").EntityID;
const Cursor = @import("../app/index.zig").Cursor;

pub fn createTextBox(app: *App) !void {
    const square_geometry = app.geometry_map.get("square").?;
    const selection_geometry = app.geometry_map.get("square_selection").?;
    const default_shader = app.shader_map.get("default").?;
    const texture_shader = app.shader_map.get("texture").?;
    const font = app.font_map.get("default").?;

    const rope = try Rope.init(app.allocator, 64, "");
    const rope_text = try rope.printZ(app.allocator);
    defer app.allocator.free(rope_text);

    const side_length: f32 = 0x180.0;

    const input_id = try app.world.newEntity(.{
        .text_box = {},
        .blink_offset = @as(u64, 0),
        .collides = {},
        .collision_local_radius_sq = @as(f32, 0.5),
        .collision_point_fn = &index.squareCollision,
        .selectable = {},
        .selection_geometry = selection_geometry,
        .holdable = {},

        .camera = app.screen_camera,
        .color = graphics.Vec3{ .x = 0x.4, .y = 0x.4, .z = 0x.6 },
        .geometry = square_geometry,
        .shader = default_shader,

        .translate = graphics.Vec3{ .x = 0x60, .y = 0x60, .z = app.newDepth() },
        .rotate = @as(f32, 0),
        .scale = graphics.Vec2{ .x = side_length, .y = side_length },
        .local_translate = graphics.Vec2{ .x = 0.5, .y = 0.5 },
        .transform = graphics.Mat4.identity,
        .inverse_transform = graphics.Mat4.identity,
        .update_transform = {},
    });
    errdefer _ = app.remove(input_id);
    try app.prependRenderNode(input_id);

    const cursor_id = try app.world.newEntity(.{
        .camera = app.screen_camera,
        .color = graphics.Vec3.white,
        .geometry = square_geometry,
        .shader = default_shader,

        .translate = graphics.Vec3.zero,
        .rotate = @as(f32, 0),
        .scale = graphics.Vec2{ .x = 2, .y = 24 },
        .local_translate = graphics.Vec2{ .x = 0.5, .y = 0.5 },
        .transform = graphics.Mat4.identity,
        .inverse_transform = graphics.Mat4.identity,
        .update_transform = {},
    });
    errdefer _ = app.remove(cursor_id);
    // dont add cursor as a render node. It renders when the text box renders

    try app.world.setComponent(input_id, "cursor", cursor_id);
    errdefer app.world.removeComponent(input_id, EntityID, "cursor") catch {};

    const text_color = sdl.Color{ .r = 0xFF, .g = 0x00, .b = 0x00 };

    const text_entity_side_length = side_length - 16;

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

        .translate = graphics.Vec3{ .x = 0x60, .y = 0x60, .z = app.newDepth() },
        .rotate = @as(f32, 0),
        .scale = graphics.Vec2{ .x = text_entity_side_length, .y = text_entity_side_length },
        .local_translate = graphics.Vec2{ .x = 0.5, .y = 0.5 },
        .transform = graphics.Mat4.identity,
        .inverse_transform = graphics.Mat4.identity,
        .update_transform = {},
    });
    errdefer _ = app.remove(text_id);

    try app.world.setComponent(input_id, "text", text_id);
    // dont add text as a render node. It renders when the text box renders
}
