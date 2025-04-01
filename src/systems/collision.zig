const std = @import("std");

const App = @import("../app/index.zig").App;
const node_module = @import("../app/node.zig");
const EntityID = @import("../ecs/world.zig").EntityID;
const glm = @import("../glm/index.zig");
const HeldQuery = @import("held.zig").HeldQuery;

pub const CollideQuery = struct{
    transform: *glm.Mat4,
    inverse_transform: *glm.Mat4,
    collides: void,
    collision_local_radius_sq: *f32,
    camera: *EntityID,
};

pub fn findIntersections(app: *App) !void {
    if (app.world.querySingle(HeldQuery, null) != null) return;

    const find_list = try app.world.queryIds(CollideQuery, null);
    defer find_list.deinit();

    var intersection_id: ?EntityID = null;
    const cameras = [_]EntityID{app.screen_camera, app.world_camera};
    for (cameras) |camera| {
        if (findCameraIntersections(app, camera, find_list) catch continue) |id| {
            intersection_id = id;

            if (app.hovered) |previous_hovered| {
                if (app.world.getComponent(previous_hovered, glm.Vec3, "color")) |color| {
                    color.* = .blue;
                }
            }

            app.hovered = id;
            if (app.world.getComponent(id, glm.Vec3, "color")) |color| {
                color.* = .white;
            }

            // Only take the first intersection found across all cameras
            break;
        } else if (app.hovered) |previous_hovered| {
            if (app.world.getComponent(previous_hovered, glm.Vec3, "color")) |color| {
                color.* = .blue;
            }
            app.hovered = null;
        }
    }
}

fn findCameraIntersections(app: *App, camera_id: EntityID, find_list: std.ArrayList(u64)) !?EntityID {
    _ = find_list;

    var maybe_node = app.render_list.first;
    while (maybe_node) |node| {
        const id = node.data;
        maybe_node = node.next;

        const item = app.world.matchComponents(id, CollideQuery) orelse continue;
        if (item.camera.* != camera_id) continue;

        var point = (try app.screenToCamera(item.camera.*, app.mouse)).vec4(0, 1);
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
