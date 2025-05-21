const std = @import("std");

const graphics = @import("../graphics/index.zig");

const App = @import("../app/index.zig").App;
const EntityID = @import("../ecs/world.zig").EntityID;

const TransformQuery = struct{
    translate: *const graphics.Vec3,
    rotate: *const f32,
    scale: *const graphics.Vec2,
    local_translate: *const graphics.Vec2,
    transform: *graphics.Mat4,
    inverse_transform: *graphics.Mat4,
    update_transform: void,
};

pub fn updateTransforms(app: *App) void {
    var query_list = app.world.queryIds(TransformQuery, null) catch return;
    defer query_list.deinit();

    for (query_list.items) |id| {
        const item = app.world.matchComponents(id, TransformQuery) orelse continue;

        item.transform.* = item.translate.mat4Translate();
        item.transform.mulWith(&graphics.Mat4.rotate(item.rotate.*));
        item.transform.mulWith(&item.scale.mat4Scale(1));
        item.transform.mulWith(&item.local_translate.mat4Translate(0));
        item.inverse_transform.inverseOf(item.transform);
        app.world.unsetFlag(id, "update_transform") catch continue;
    }
}
