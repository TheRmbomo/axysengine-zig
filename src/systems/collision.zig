const std = @import("std");

const App = @import("../app/index.zig").App;
const node_module = @import("../app/node.zig");
const EntityID = @import("../ecs/world.zig").EntityID;
const glm = @import("../glm/index.zig");
const HeldQuery = @import("drag.zig").HeldQuery;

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

            if (app.hovered) |_| {
                // blur
            }

            app.hovered = id;

            // focus

            // Only take the first intersection found across all cameras
            break;
        } else if (app.hovered) |_| {
            // blur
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

        var point4 = (try app.screenToCamera(item.camera.*, app.mouse)).vec4(0, 1);
        item.inverse_transform.mul4x1With(&point4); // world to local
        
        const point = point4.vec2();

        if (point.len2() > item.collision_local_radius_sq.*) continue;
        if (app.world.getComponent(id, *const fn (*App, EntityID, glm.Vec2) bool, "collision_point_fn")) |collision_fn_ptr| {
            if (!collision_fn_ptr.*(app, id, point)) continue;
        }

        return id;
    }
    return null;
}
