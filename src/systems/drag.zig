const std = @import("std");

const graphics = @import("../graphics/index.zig");

const App = @import("../app/index.zig").App;
const Node = @import("../app/Node.zig");
const EntityID = @import("../ecs/world.zig").EntityID;

pub const HeldQuery = struct{
    id: EntityID,
    held: void,
};

pub fn updateDrag(app: *App) !void {
    if (app.mouse_dragging_left) {
        var held_query_list = try app.world.queryIds(HeldQuery, null);
        defer held_query_list.deinit();

        for (held_query_list.items) |id| {
            const held_data = app.world.matchComponents(id, struct{
                update_transform: void,
                translate: *graphics.Vec3,
                hold_offset: *graphics.Vec2,
                camera: *EntityID,
            }) orelse continue;

            var new_position = try app.screenToCamera(held_data.camera.*, app.mouse);
            new_position.addWith(held_data.hold_offset);
            held_data.translate.x = new_position.x;
            held_data.translate.y = new_position.y;
            try app.world.setFlag(id, "update_transform");

            if (app.world.getComponent(id, *Node, "node")) |node| {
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
