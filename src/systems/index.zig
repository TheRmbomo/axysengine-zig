const std = @import("std");

const App = @import("../app/index.zig").App;
const EntityID = @import("../ecs/world.zig").EntityID;
const glm = @import("../glm/index.zig");
pub const findIntersections = @import("collision.zig").findIntersections;
pub const HeldQuery = @import("collision.zig").HeldQuery;
// pub const HoveredQuery = @import("collision.zig").HoveredQuery;
pub const render = @import("render.zig").render;
pub const updateHeld = @import("collision.zig").updateHeld;
pub const updateLinks = @import("link.zig").updateLinks;
pub const updateTransforms = @import("transform.zig").updateTransforms;

pub const Depth = packed struct(u32) {
    depth: u24,
    layer: u8,
};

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

        var projection_matrix = camera.projection_scale.mat4Scale(1);

        camera.view_projection_matrix.mulOf(
            &projection_matrix,
            camera.transform
        );

        camera.inverse_view_projection_matrix.inverseOf(camera.view_projection_matrix);

        try app.world.unsetFlag(id, "update_projection");
    }
}
