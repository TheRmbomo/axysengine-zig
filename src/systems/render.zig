const std = @import("std");

const gl = @import("gl");
const sdl = @import("sdl2");

const App = @import("../app/index.zig").App;
const EntityID = @import("../ecs/world.zig").EntityID;
const Geometry = @import("../gl/geometry.zig").Geometry;
const Shader = @import("../gl/shader.zig").Shader;
const glm = @import("../glm/index.zig");

pub const RenderQuery = struct {
    id: EntityID,
    geometry: *const Geometry,
    shader: *const Shader,

    camera: *const EntityID,
    transform: *const glm.Mat4,
};

pub fn render(app: *App, time: u64) !void {
    gl.clear(.{ .color = true });

    try renderCamera(app, app.world_camera, time);
    try renderCamera(app, app.screen_camera, time);

    sdl.gl.swapWindow(app.window.sdl_id);
}

const RenderItem = struct {
    id: EntityID,
    geometry: Geometry,
    shader: Shader,
    transform: glm.Mat4,
};

fn renderCamera(app: *App, camera_id: EntityID, time: u64) !void {
    // Depth mask must be enabled before it can be cleared.
    var depth_mask = true;
    gl.depthMask(true);
    gl.clear(.{ .depth = true });

    var transparent_items_list = std.ArrayListUnmanaged(RenderItem).empty;
    defer transparent_items_list.deinit(app.allocator);

    var maybe_node = app.render_list.first;
    while (maybe_node) |node| {
        maybe_node = node.next;

        if (app.transparency_sentinel == node) {
            depth_mask = false;
            gl.depthMask(false);
            continue;
        }

        const id = node.data;
        const item = app.world.matchComponents(id, RenderQuery) orelse continue;
        if (item.camera.* != camera_id) continue;

        try drawSelection(app, id, item);
        try drawItem(app, id, item);
        try drawTextBox(app, id, item, time);

        try addTextureRender(app, id, item, camera_id, &transparent_items_list);
    }

    std.mem.sort(RenderItem, transparent_items_list.items, {}, sortTransparentRenderItems);

    gl.depthMask(false);

    for (transparent_items_list.items) |item| {
        gl.useProgram(item.shader.program);
        try item.shader.load(.empty, app, &item.shader, item.id, &item.transform);
        item.geometry.draw();
    }
}

fn drawItem(app: *App, id: EntityID, item: RenderQuery) !void {
    gl.useProgram(item.shader.program);

    var ctx = Shader.Context.empty;
    if (app.world.getComponent(id, glm.Vec3, "color")) |color| {
        if (app.hovered == id) {
            ctx.put(app.allocator, "color", &glm.Vec3{ .x = 0x.E, .y = 0x.E, .z = 0x.E }) catch {};
        } else {
            ctx.put(app.allocator, "color", color) catch {};
        }
    }
    defer ctx.deinit(app.allocator);

    try item.shader.load(ctx, app, item.shader, id, item.transform);
    item.geometry.draw();
}

fn sortTransparentRenderItems(_: void, a: RenderItem, b: RenderItem) bool {
    // Render back to front
    return a.transform.data[3][2] > b.transform.data[3][2];
}

fn drawSelection(app: *App, id: EntityID, item: RenderQuery) !void {
    if (!app.world.hasFlag(id, "selected")) return;

    const default_shader = app.shader_map.get("default")
        orelse return error.MissingShader;

    const selection_geometry = app.world.getComponent(id, Geometry, "selection_geometry")
        orelse return;

    gl.useProgram(default_shader.program);

    var transform = item.transform.*;

    // Move forward above its parent
    transform.mulWith(&glm.Mat4.translate(0, 0, -1 * std.math.floatEps(f32)));

    var selection_ctx = Shader.Context.empty;
    var color = glm.Vec3.cyan;
    if (id == app.input_focused) color = .magenta;

    selection_ctx.put(app.allocator, "color", &color) catch {};
    defer selection_ctx.deinit(app.allocator);

    try item.shader.load(selection_ctx, app, item.shader, id, &transform);
    selection_geometry.draw();
}

fn addTextureRender(app: *App, id: EntityID, item: RenderQuery, camera_id: EntityID, list: *std.ArrayListUnmanaged(RenderItem)) !void {
    if (!app.world.hasComponent(id, gl.Texture, "texture")) return;

    const square_geometry = app.geometry_map.get("square")
        orelse return error.MissingGeometry;

    const texture_shader = app.shader_map.get("texture")
        orelse return error.MissingShader;

    var transform = item.transform.*;

    // Move in front of parent
    // gl.depthFunc(.less_or_equal);
    transform.mulWith(&glm.Mat4.translate(0, 0, -1.0 * std.math.floatEps(f32)));

    // var height_multiplier: f32 = 0x.E;
    // if (app.world.getComponent(id, sdl.Surface, "text")) |text| {
    //     height_multiplier *= @as(f32, @floatFromInt(text.ptr.h))/@as(f32, @floatFromInt(text.ptr.w));
    // }
    //
    // if (app.world.getComponent(camera_id, glm.Vec2, "scale")) |scale| {
    //     height_multiplier *= -std.math.sign(scale.*.y);
    // }
    //
    // transform.mulWith(&glm.Mat4.scale(0x.E, height_multiplier, 1));

    if (app.world.getComponent(camera_id, glm.Vec2, "scale")) |scale| {
        transform.mulWith(&glm.Mat4.scale(1, -std.math.sign(scale.*.y), 1));
    }

    list.append(app.allocator, .{
        .id = id,
        .geometry = square_geometry,
        .shader = texture_shader,
        .transform = transform,
    }) catch {};
}

fn drawTextBox(app: *App, id: EntityID, item: RenderQuery, time: u64) !void {
    if (!app.world.hasFlag(id, "text_box")) return;

    const text_box = app.world.matchComponents(id, struct{
        cursor: *const EntityID,
        text: *const EntityID,
        blink_offset: *u64,
    }) orelse return;

    if (app.world.hasComponent(text_box.text.*, sdl.Surface, "text")) {
        if (app.world.matchComponents(text_box.text.*, RenderQuery)) |text_entity| {
            gl.useProgram(text_entity.shader.program);

            gl.disable(.depth_test);
            try item.shader.load(.empty, app, text_entity.shader, text_box.text.*, text_entity.transform);
            text_entity.geometry.draw();
            gl.enable(.depth_test);
        }
    }

    if (app.world.hasFlag(id, "focused")) {
        const blink_offset = (time - text_box.blink_offset.*) % @as(u32, 1e9);
        if (app.world.matchComponents(text_box.cursor.*, RenderQuery)) |cursor| render_cursor: {
            if (blink_offset > @as(u32, 5e8)) break :render_cursor;

            gl.useProgram(cursor.shader.program);

            var cursor_ctx = Shader.Context.empty;
            if (app.world.getComponent(text_box.cursor.*, glm.Vec3, "color")) |color|
                cursor_ctx.put(app.allocator, "color", color) catch {};
            defer cursor_ctx.deinit(app.allocator);

            gl.disable(.depth_test);
            try item.shader.load(cursor_ctx, app, cursor.shader, text_box.cursor.*, cursor.transform);
            cursor.geometry.draw();
            gl.enable(.depth_test);
        }
    }
}
