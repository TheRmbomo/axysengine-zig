const std = @import("std");

const App = @import("../app/index.zig").App;
const node_module = @import("../app/node.zig");
const EntityID = @import("../ecs/world.zig").EntityID;
const glm = @import("../glm/index.zig");

pub const HeldQuery = struct{
    id: EntityID,
    held: void,
};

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

            if (app.world.getComponent(id, *node_module.Node, "node")) |node| {
                var maybe_link_end_node = node.*.links.first;
                while (maybe_link_end_node) |link_end_node| {
                    maybe_link_end_node = link_end_node.next;
                    const link_id = link_end_node.data.link.id;
                    app.world.setFlag(link_id, "update_link") catch continue;
                }
            }
        }
    }
}
