const std = @import("std");

const gl = @import("gl");
const sdl = @import("sdl2");

const App = @import("../app/index.zig").App;
const EntityID = @import("../ecs/world.zig").EntityID;
const Geometry = @import("../gl/geometry.zig").Geometry;
const primitives = @import("../gl/primitives.zig");
const Shader = @import("../gl/shader.zig").Shader;
const glm = @import("../glm/index.zig");

pub const RenderQuery = struct {
    id: EntityID,
    geometry: *const Geometry,
    primitive_type: *const gl.PrimitiveType,
    shader: *const Shader,

    camera: *const EntityID,
    transform: *const glm.Mat4,
};

pub fn render(app: *App) !void {
    gl.clear(.{ .color = true, .depth = true });

    // gl.enable(.depth_test);
    // gl.depthFunc(.less);

    // Needed to avoid render bug
    gl.depthMask(true);

    gl.binding.depthRange(0.0, 0x.0F);
    try renderCamera(app, app.screen_camera);
    gl.binding.depthRange(0x.1, 1.0);
    try renderCamera(app, app.world_camera);

    sdl.gl.swapWindow(app.window.sdl_id);
}

const RenderItem = struct {
    id: EntityID,
    geometry: *const Geometry,
    shader: *const Shader,
    primitive: *const primitives.Primitive,
    transform: glm.Mat4,
};

fn renderCamera(app: *App, camera_id: EntityID) !void {
    // Needed to avoid render bug
    gl.clear(.{ .depth = true });

    const square_geometry = app.geometry_map.get("square")
        orelse return error.MissingGeometry;

    const selection_geometry = app.geometry_map.get("selection")
        orelse return error.MissingGeometry;

    const default_shader = app.shader_map.get("default")
        orelse return error.MissingShader;

    const texture_shader = app.shader_map.get("texture")
        orelse return error.MissingShader;

    var transparent_items_list = std.ArrayListUnmanaged(RenderItem).empty;
    defer transparent_items_list.deinit(app.allocator);

    var depth_mask = true;
    gl.depthMask(true);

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

        gl.useProgram(item.shader.program);

        var ctx = Shader.Context.empty;
        if (app.world.getComponent(id, glm.Vec3, "color")) |color|
            ctx.put(app.allocator, "color", color) catch {};
        defer ctx.deinit(app.allocator);

        try item.shader.load(ctx, app, item.shader, id, item.transform);
        gl.bindVertexArray(item.geometry.vao);
        gl.drawElements(item.primitive_type.*, item.geometry.indices, .unsigned_int, 0);

        if (app.world.hasFlag(id, "selected")) {
            gl.useProgram(default_shader.program);

            var selection_ctx = Shader.Context.empty;
            selection_ctx.put(app.allocator, "color", &glm.Vec3.cyan) catch {};
            defer selection_ctx.deinit(app.allocator);

            try item.shader.load(selection_ctx, app, item.shader, id, item.transform);
            gl.bindVertexArray(selection_geometry.vao);
            gl.drawElements(primitives.selection.type, primitives.selection.indices.len, .unsigned_int, 0);
        }

        if (app.world.hasComponent(id, gl.Texture, "texture")) {
            var transform = item.transform.*;

            // Move forward above its parent
            transform.mulWith(&glm.Mat4.translate(0, 0, -1 * std.math.floatEps(f32)));

            var height_multiplier: f32 = 0.9;
            if (app.world.getComponent(id, sdl.Surface, "text")) |text| {
                height_multiplier *= @as(f32, @floatFromInt(text.ptr.h))/@as(f32, @floatFromInt(text.ptr.w));
            }

            transform.mulWith(&glm.Mat4.scale(0.9, -height_multiplier, 1));

            transparent_items_list.append(app.allocator, .{
                .id = id,
                .geometry = &square_geometry,
                .shader = &texture_shader,
                .primitive = &primitives.square,
                .transform = transform,
            }) catch {};
        }
    }

    std.mem.sort(RenderItem, transparent_items_list.items, {}, sortRenderItems);

    gl.depthMask(false);
    for (transparent_items_list.items) |item| {
        gl.useProgram(item.shader.program);

        try item.shader.load(.empty, app, item.shader, item.id, &item.transform);
        gl.bindVertexArray(item.geometry.vao);
        gl.drawElements(item.primitive.type, item.geometry.indices, .unsigned_int, 0);
    }
}

fn sortRenderItems(_: void, a: RenderItem, b: RenderItem) bool {
    return a.transform.data[3][3] < b.transform.data[3][3];
}
