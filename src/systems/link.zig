const std = @import("std");

const App = @import("../app/index.zig").App;
const EntityID = @import("../ecs/world.zig").EntityID;
const glm = @import("../glm/index.zig");
const Link = @import("../app/link.zig").Link;

const LinkQuery = struct{
    link: *const App.LinkPtr,

    translate: *glm.Vec2,
    rotate: *f32,
    scale: *glm.Vec2,
    local_translate: *glm.Vec2,

    camera: *EntityID,

    node_a: *?EntityID,
    node_b: *?EntityID,
};

pub fn updateLinks(app: *App) !void {
    var query_list = app.world.queryIds(LinkQuery, null) catch return;
    defer query_list.deinit();

    for (query_list.items) |id| {
        const link = app.world.matchComponents(id, LinkQuery) orelse continue;

        const translate_begin: glm.Vec2 =
            if (link.node_a.*) |node_a|
                if (app.world.getComponent(node_a, glm.Vec2, "translate")) |translate|
                    translate.*
                else return
            else return;

        const maybe_translate_end: ?glm.Vec2 =
            if (link.node_b.*) |node_b|
                if (app.world.getComponent(node_b, glm.Vec2, "translate")) |translate|
                    translate.*
                else null
            else null;

        const translate_end =
            if (maybe_translate_end) |end| end
            else app.screenToCamera(link.camera.*, app.mouse);

        const delta = translate_end.sub(&translate_begin);
        const d_len = delta.len();
        const radians: f32 = -std.math.atan2(delta.y, delta.x);

        const begin_radius = 0.5 + 0x.15;
        const end_radius = 0.5 + 0x.15;

        const begin_factor: f32 = begin_radius/d_len;
        const end_factor: f32 = end_radius/d_len;
    
        const begin_edge = delta.mulScalar(begin_factor);
        const end_edge = delta.mulScalar(end_factor);

        link.translate.* = translate_begin;
        link.translate.addWith(&begin_edge);
        link.translate.addWith(&translate_end);
        link.translate.subWith(&end_edge);
        link.translate.mulWithScalar(0.5);

        link.scale.* = .{ .x = @max(0, d_len - begin_radius - end_radius), .y = 0x.0C };

        link.rotate.* = radians;

        try app.world.setFlag(id, "update_transform");
    }
}
