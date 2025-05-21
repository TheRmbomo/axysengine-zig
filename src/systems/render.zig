const std = @import("std");

const gl = @import("gl");
const sdl = @import("sdl2");

const graphics = @import("../graphics/index.zig");

const App = @import("../app/index.zig").App;
const EntityID = @import("../ecs/world.zig").EntityID;

pub const RenderQuery = struct {
    id: EntityID,
    geometry: *const graphics.Geometry,
    shader: *const graphics.Shader,
    transform: *const graphics.Mat4,
};

pub fn render(app: *App, transparent_items_list: *TransparentItemList, time: u64) !void {
    gl.clear(.{ .color = true });

    try renderCamera(app, transparent_items_list, app.world_camera, time);
    try renderCamera(app, transparent_items_list, app.screen_camera, time);

    sdl.gl.swapWindow(app.window.sdl);
}

const RenderItem = struct {
    id: EntityID,
    geometry: graphics.Geometry,
    shader: graphics.Shader,
    transform: graphics.Mat4,
};

pub const TransparentItemList = std.ArrayListUnmanaged(RenderItem);

fn renderCamera(app: *App, transparent_items_list: *TransparentItemList, camera_id: EntityID, time: u64) !void {
    // Depth mask must be enabled before it can be cleared.
    var depth_mask = true;
    gl.depthMask(true);
    gl.clear(.{ .depth = true });

    // var transparent_items_list = std.ArrayListUnmanaged(RenderItem).empty;
    // defer transparent_items_list.deinit(app.allocator);

    var maybe_node = app.render_list.first;
    while (maybe_node) |node| {
        maybe_node = node.next;

        if (app.transparency_sentinel == node) {
            depth_mask = false;
            gl.depthMask(false);
            continue;
        }

        const id = node.data;
        const item = app.world.matchComponents(id, RenderQuery).?;
        if (app.world.getComponent(id, EntityID, "camera").?.* != camera_id) continue;

        try drawSelection(app, camera_id, item);
        try drawItem(app, camera_id, item);
        try drawTextBox(app, camera_id, item, time);
        try addTextureRender(app, camera_id, item, transparent_items_list);
    }

    std.mem.sort(RenderItem, transparent_items_list.items, {}, sortTransparentRenderItems);

    gl.depthMask(false);

    for (transparent_items_list.items) |item| try drawItem(app, camera_id, .{
        .id = item.id,
        .geometry = &item.geometry,
        .shader = &item.shader,
        .transform = &item.transform,
    });
    transparent_items_list.clearRetainingCapacity();
}

fn drawItem(app: *App, camera_id: EntityID, item: RenderQuery) !void {
    try item.shader.load(app, switch (item.shader.type) {
        .default => .{ .default = .{
            .camera_id = camera_id,
            .transform = item.transform,
            .color = (
                if (app.world.getComponent(item.id, graphics.Vec3, "color")) |color_ptr| color_ptr.vec4(1)
                else if (app.world.getComponent(item.id, graphics.Vec4, "color")) |color_ptr| color_ptr.*
                else graphics.Vec4.magenta
            ),
        } },
        .texture => texture: {
            const texture: graphics.Texture = app.world.getComponent(item.id, graphics.Texture, "texture").?.*;
            break :texture .{ .texture = .{
                .camera_id = camera_id,
                .transform = item.transform,
                .texture = texture,
            } };
        },
        else => .none
    });
    item.geometry.draw();
}

fn sortTransparentRenderItems(_: void, a: RenderItem, b: RenderItem) bool {
    // Render back to front
    return a.transform.data[3][2] > b.transform.data[3][2];
}

fn drawSelection(app: *App, camera_id: EntityID, item: RenderQuery) !void {
    if (!app.world.hasFlag(item.id, "selected")) return;

    const transform = item.transform.*;

    gl.depthFunc(.less_or_equal);

    // Move forward above its parent
    // transform.mulWith(&graphics.Mat4.translate(0, 0, -1 * std.math.floatEps(f32)));

    try item.shader.load(app, .{ .default = .{
        .camera_id = camera_id,
        .transform = &transform,
        .color = if (item.id != app.input_focused) .cyan else .magenta,
    } });
    app.world.getComponent(item.id, graphics.Geometry, "selection_geometry").?.draw();

    gl.depthFunc(.less);
}

fn addTextureRender(
    app: *App, camera_id: EntityID, item: RenderQuery, list: *TransparentItemList,
) !void {
    if (!app.world.hasComponent(item.id, graphics.Texture, "texture")) return;

    const square_geometry = app.geometry_map.get("square").?;
    const texture_shader = app.shader_map.get("texture").?;

    var transform = item.transform.*;

    // Move in front of parent
    // transform.mulWith(&graphics.Mat4.translate(0, 0, -1.0 * std.math.floatEps(f32)));

    gl.depthFunc(.less_or_equal);
    defer gl.depthFunc(.less);

    // var height_multiplier: f32 = 0x.E;
    // if (app.world.getComponent(id, sdl.Surface, "text")) |text| {
    //     height_multiplier *= @as(f32, @floatFromInt(text.ptr.h))/@as(f32, @floatFromInt(text.ptr.w));
    // }
    //
    // if (app.world.getComponent(camera_id, graphics.Vec2, "scale")) |scale| {
    //     height_multiplier *= -std.math.sign(scale.*.y);
    // }
    //
    // transform.mulWith(&graphics.Mat4.scale(0x.E, height_multiplier, 1));

    const scale = app.world.getComponent(camera_id, graphics.Vec2, "scale").?;
    transform.mulWith(&graphics.Mat4.scale(1, -std.math.sign(scale.*.y), 1));

    list.append(app.allocator, .{
        .id = item.id,
        .geometry = square_geometry,
        .shader = texture_shader,
        .transform = transform,
    }) catch {};
}

fn drawTextBox(app: *App, camera_id: EntityID, item: RenderQuery, time: u64) !void {
    if (!app.world.hasFlag(item.id, "text_box")) return;

    const text_box = app.world.matchComponents(item.id, struct{
        cursor: *const EntityID,
        text: *const EntityID,
        blink_offset: *u64,
    }).?;

    gl.disable(.depth_test);
    defer gl.enable(.depth_test);

    if (app.world.hasComponent(text_box.text.*, sdl.Surface, "text")) {
        const text_entity = app.world.matchComponents(text_box.text.*, RenderQuery).?;
        try drawItem(app, camera_id, text_entity);
    }

    if (app.world.hasFlag(item.id, "focused")) render_cursor: {
        const blink_offset = (time - text_box.blink_offset.*) % @as(u32, 1e9);
        if (blink_offset > @as(u32, 5e8)) break :render_cursor;

        const cursor = app.world.matchComponents(text_box.cursor.*, RenderQuery).?;
        try drawItem(app, camera_id, cursor);
    }
}
