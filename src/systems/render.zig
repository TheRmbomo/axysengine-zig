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
    geometry: *Geometry,
    primitive_type: *gl.PrimitiveType,
    shader: *Shader,

    camera: *EntityID,
    transform: *glm.Mat4,
    color: *glm.Vec3,
};

pub fn render(app: *App) !void {
    gl.clear(.{ .color = true, .depth = true });

    const find_list = try app.world.queryIds(RenderQuery, null);
    defer find_list.deinit();

    gl.binding.depthRange(0.0, 0.499);
    try renderCamera(app, app.screen_camera, find_list);
    gl.binding.depthRange(0.5, 1.0);
    try renderCamera(app, app.world_camera, find_list);

    sdl.gl.swapWindow(app.window.sdl_id);
}

fn renderCamera(app: *App, camera_id: EntityID, find_list: std.ArrayList(u64)) !void {
    _ = find_list;

    var i: f32 = 0;

    var maybe_node = app.render_list.first;
    while (maybe_node) |node| {
        const id = node.data;
        maybe_node = node.next;

        defer i += 10 * std.math.floatEps(f32);

        const item = app.world.matchComponents(id, RenderQuery) orelse continue;
        if (item.camera.* != camera_id) continue;
        if (item.shader.locations.len < 2) continue;

        const camera = app.world.matchComponents(item.camera.*, struct{
            view_projection_matrix: *glm.Mat4,
        }) orelse continue;

        gl.useProgram(item.shader.program);

        const transform = item.transform.mul(&glm.Mat4.translate(0, 0, i));

        camera.view_projection_matrix.mul(&transform).load(item.shader.locations[0]);
        gl.uniform3fv(item.shader.locations[1], &[_][3]f32{ item.color.toArray() });
        gl.bindVertexArray(item.geometry.vao);
        gl.drawArrays(item.primitive_type.*, 0, item.geometry.vertices);

        if (app.world.hasFlag(id, "selected")) render_selection: {
            const geometry = app.geometry_map.get("selection") orelse break :render_selection;
            const default_shader = app.shader_map.get("default") orelse break :render_selection;
            if (default_shader.locations.len < 2) break :render_selection;

            camera.view_projection_matrix.mul(&transform).load(default_shader.locations[0]);
            gl.uniform3fv(default_shader.locations[1], &[_][3]f32{ glm.Vec3.cyan.toArray() });
            gl.bindVertexArray(geometry.vao);
            gl.drawArrays(primitives.selection.type, 0, geometry.vertices);
        }
    }
}

