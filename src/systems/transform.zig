const std = @import("std");

const App = @import("../app/index.zig").App;
const EntityID = @import("../ecs/world.zig").EntityID;
const glm = @import("../glm/index.zig");

const TransformQuery = struct{
    translate: *const glm.Vec2,
    rotate: *const f32,
    scale: *const glm.Vec2,
    local_translate: *const glm.Vec2,
    transform: *glm.Mat4,
    inverse_transform: *glm.Mat4,
    update_transform: void,
};

pub fn updateTransforms(app: *App) void {
    var query_list = app.world.queryIds(TransformQuery, null) catch return;
    defer query_list.deinit();

    for (query_list.items) |id| {
        const item = app.world.matchComponents(id, TransformQuery) orelse continue;

        item.transform.* = item.translate.mat4Translate(0);
        item.transform.mulWith(&glm.Mat4.rotate(item.rotate.*));
        item.transform.mulWith(&item.scale.mat4Scale(1));
        item.transform.mulWith(&item.local_translate.mat4Translate(0));
        item.inverse_transform.inverseOf(item.transform);
        app.world.unsetFlag(id, "update_transform") catch continue;
    }
}
