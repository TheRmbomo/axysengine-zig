const std = @import("std");

const gl = @import("gl");
const sdl = @import("sdl2");

const App = @import("app.zig").App;
const Camera = @import("app.zig").OrthoCamera;
const Window = @import("app.zig").Window;
const world = @import("ecs/world.zig");
const EntityID = @import("ecs/world.zig").EntityID;
const Geometry = @import("gl/geometry.zig").Geometry;
const glm = @import("glm/index.zig");

const springs = @import("springs.zig");

pub const Shader = struct {
    program: gl.Program,
    locations: []const ?u32,
};

const TransformQuery = struct{
    translate: *const glm.Vec2,
    scale: *const glm.Vec2,
    local_translate: ?*const glm.Vec2,
    transform: *glm.Mat4,
    inverse_transform: *glm.Mat4,
    update_transform: void,
};

pub const Depth = packed struct(u32) {
    depth: u24,
    layer: u8,
};

pub fn updateTransforms(app: *App) !void {
    var query_list = try app.world.queryIds(TransformQuery, null);
    defer query_list.deinit();

    for (query_list.items) |id| {
        const item = app.world.matchComponents(id, TransformQuery) orelse continue;

        item.transform.* = item.translate.mat4Translate(0);
        item.transform.mulWith(&item.scale.mat4Scale(1));

        if (item.local_translate) |local_translate| {
            item.transform.mulWith(&local_translate.mat4Translate(0));
        }

        item.inverse_transform.inverseOf(item.transform);
        try app.world.unsetFlag(id, "update_transform");
    }
}

const UpdateCameraQuery = struct{
    update_projection: void,
    transform: *glm.Mat4,
    projection_scale: *glm.Vec2,
    view_projection_matrix: *glm.Mat4,
    inverse_view_projection_matrix: *glm.Mat4,
};

pub fn updateCamera(app: *App) !void {
    var query_list = try app.world.queryIds(UpdateCameraQuery, null);
    defer query_list.deinit();

    for (query_list.items) |id| {
        const camera = app.world.matchComponents(id, UpdateCameraQuery) orelse continue;

        // const far: f32 = @floatFromInt(std.math.maxInt(u32));
        // const near: f32 = -1;
        // const far: f32 = 1;
        // const near: f32 = @floatFromInt(-std.math.maxInt(u16));

        // const far: f32 = 1;
        // const near: f32 = -1;
        // const fmn = 1/(far-near);

        // const projection_matrix = glm.Mat4{ .data = .{
        // .{ camera.projection_scale.x, 0, 0, 0 },
        // .{ 0, camera.projection_scale.y, 0, 0 },
        // .{ 0, 0, -2 * fmn, 0 },
        // .{ 0, 0, -(far + near) * fmn, 1 },
        // } };

        var projection_matrix = camera.projection_scale.mat4Scale(1);

        camera.view_projection_matrix.mulOf(
            &projection_matrix,
            camera.transform
        );

        camera.inverse_view_projection_matrix.inverseOf(camera.view_projection_matrix);

        try app.world.unsetFlag(id, "update_projection");
    }
}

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
        if (item.shader.locations.len < 2) { continue; }

        const camera = app.world.matchComponents(item.camera.*, struct{
            view_projection_matrix: *glm.Mat4,
        }) orelse continue;

        gl.useProgram(item.shader.program);

        const transform = item.transform.mul(&glm.Mat4.translate(0, 0, i));

        camera.view_projection_matrix.mul(&transform).load(item.shader.locations[0]);
        gl.uniform3fv(item.shader.locations[1], &[_][3]f32{ item.color.toArray() });
        gl.bindVertexArray(item.geometry.vao);
        gl.drawArrays(item.primitive_type.*, 0, item.geometry.vertices);
    }
}

pub fn swapWindow(app: *App) !void {
    sdl.gl.swapWindow(app.window.sdl_id);
}

const CollideQuery = struct{
    transform: *glm.Mat4,
    inverse_transform: *glm.Mat4,
    collides: void,
    collision_local_radius_sq: *f32,
    camera: *EntityID,
};

pub const HoveredQuery = struct{
    id: EntityID,
    hovered: void,
};

pub const HeldQuery = struct{
    id: EntityID,
    held: void,
};

pub fn findIntersections(app: *App) !void {
    if (app.world.querySingle(HeldQuery, null) != null) return;

    var point = glm.Vec4.zero;

    const find_list = try app.world.queryIds(CollideQuery, null);
    defer find_list.deinit();

    var intersection_id: ?EntityID = null;
    const cameras = [_]EntityID{app.screen_camera, app.world_camera};
    for (cameras) |camera| {
        if (findCameraIntersections(app, camera, find_list)) |id| {
            intersection_id = id;
            try app.world.setFlag(id, "hovered");
            break;
        }
    }

    var hover_query_list = try app.world.queryIds(HoveredQuery, null);
    defer hover_query_list.deinit();

    for (hover_query_list.items) |id| {
        const hovered = app.world.matchComponents(id, struct{
            transform: *glm.Mat4,
            inverse_transform: *glm.Mat4,
            collision_local_radius_sq: *f32,
            camera: *EntityID,
            color: ?*glm.Vec3,
            held: ?void,
        }) orelse continue;

        if (id != intersection_id) {
            if (hovered.color) |color| {
                color.* = .blue;
            }
            try app.world.unsetFlag(id, "hovered");
            continue;
        }

        if (!app.world.hasFlag(id, "collides")) {
            if (hovered.color) |color| {
                color.* = .blue;
            }
            try app.world.unsetFlag(id, "hovered");
            continue;
        }

        point = app.screenToCamera(hovered.camera.*, app.mouse).vec4(0, 1);
        hovered.inverse_transform.mul4x1With(&point); // world to local

        if (point.vec2().len2() <= hovered.collision_local_radius_sq.*) {
            if (app.world.getComponent(id, glm.Vec3, "color")) |color| {
                if (app.world.hasComponent(id, EntityID, "swap_id")) {
                    color.* = .blue;
                } else {
                    color.* = .white;
                }
            }
        } else {
            if (hovered.color) |color| {
                color.* = .blue;
            }
            try app.world.unsetFlag(id, "hovered");
        }
    }
}

fn findCameraIntersections(app: *App, camera_id: EntityID, find_list: std.ArrayList(u64)) ?EntityID {
    _ = find_list;

    var maybe_node = app.render_list.first;
    while (maybe_node) |node| {
        const id = node.data;
        maybe_node = node.next;

        const item = app.world.matchComponents(id, CollideQuery) orelse continue;
        if (item.camera.* != camera_id) continue;

        var point = app.screenToCamera(item.camera.*, app.mouse).vec4(0, 1);
        item.inverse_transform.mul4x1With(&point); // world to local

        if (point.vec2().len2() > item.collision_local_radius_sq.*) continue;

        if (app.world.getComponent(id, glm.Vec3, "color")) |color| {
            if (app.world.hasComponent(id, EntityID, "swap_id")) {
                color.* = .green;
            } else {
                color.* = .blue;
            }
        }

        return id;
    }
    return null;
}

pub fn updateHeld(app: *App) !void {
    if (app.mouse_dragging_left) {
        var held_query_list = try app.world.queryIds(HeldQuery, null);
        defer held_query_list.deinit();

        for (held_query_list.items) |id| {
            if (!app.world.hasFlag(id, "holdable")) {
                try app.world.unsetFlag(id, "held");
                continue;
            }

            const held_data = app.world.matchComponents(id, struct{
                update_transform: void,
                translate: *glm.Vec2,
                hold_offset: *glm.Vec2,
                camera: *EntityID,
            }) orelse continue;

            var new_position = app.screenToCamera(held_data.camera.*, app.mouse);
            new_position.addWith(held_data.hold_offset);
            held_data.translate.* = new_position;
            try app.world.setFlag(id, "update_transform");
        }
    }
}
