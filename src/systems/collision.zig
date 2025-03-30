const std = @import("std");

const App = @import("../app/index.zig").App;
const EntityID = @import("../ecs/world.zig").EntityID;
const glm = @import("../glm/index.zig");

pub const CollideQuery = struct{
    transform: *glm.Mat4,
    inverse_transform: *glm.Mat4,
    collides: void,
    collision_local_radius_sq: *f32,
    camera: *EntityID,
};

// pub const HoveredQuery = struct{
//     id: EntityID,
//     hovered: void,
// };

pub const HeldQuery = struct{
    id: EntityID,
    held: void,
};

pub fn findIntersections(app: *App) !void {
    if (app.world.querySingle(HeldQuery, null) != null) return;

    // var point = glm.Vec4.zero;

    const find_list = try app.world.queryIds(CollideQuery, null);
    defer find_list.deinit();

    var intersection_id: ?EntityID = null;
    const cameras = [_]EntityID{app.screen_camera, app.world_camera};
    for (cameras) |camera| {
        if (findCameraIntersections(app, camera, find_list)) |id| {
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

            // try app.world.setFlag(id, "hovered");
            break;
        } else if (app.hovered) |previous_hovered| {
            if (app.world.getComponent(previous_hovered, glm.Vec3, "color")) |color| {
                color.* = .blue;
            }
            app.hovered = null;
        }
    }

    // var hover_query_list = try app.world.queryIds(HoveredQuery, null);
    // defer hover_query_list.deinit();
    //
    // for (hover_query_list.items) |id| {
    //     const hovered = app.world.matchComponents(id, struct{
    //         transform: *glm.Mat4,
    //         inverse_transform: *glm.Mat4,
    //         collision_local_radius_sq: *f32,
    //         camera: *EntityID,
    //         color: ?*glm.Vec3,
    //         held: ?void,
    //     }) orelse continue;
    //
    //     if (id != intersection_id) {
    //         if (hovered.color) |color| {
    //             color.* = .blue;
    //         }
    //         try app.world.unsetFlag(id, "hovered");
    //         continue;
    //     }
    //
    //     if (!app.world.hasFlag(id, "collides")) {
    //         if (hovered.color) |color| {
    //             color.* = .blue;
    //         }
    //         try app.world.unsetFlag(id, "hovered");
    //         continue;
    //     }
    //
    //     point = app.screenToCamera(hovered.camera.*, app.mouse).vec4(0, 1);
    //     hovered.inverse_transform.mul4x1With(&point); // world to local
    //
    //     if (point.vec2().len2() <= hovered.collision_local_radius_sq.*) {
    //         if (app.world.getComponent(id, glm.Vec3, "color")) |color| {
    //             if (app.world.hasComponent(id, EntityID, "swap_id")) {
    //                 color.* = .blue;
    //             } else {
    //                 color.* = .white;
    //             }
    //         }
    //     } else {
    //         if (hovered.color) |color| {
    //             color.* = .blue;
    //         }
    //         try app.world.unsetFlag(id, "hovered");
    //     }
    // }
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
