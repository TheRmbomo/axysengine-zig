const std = @import("std");

const graphics = @import("../graphics/index.zig");

const App = @import("../app/index.zig").App;
const EntityID = @import("../ecs/world.zig").EntityID;

const UpdateCameraQuery = struct{
    update_projection: void,
    transform: *graphics.Mat4,
    projection_scale: *graphics.Vec2,
    view_projection_matrix: *graphics.Mat4,
    inverse_view_projection_matrix: *graphics.Mat4,
};

pub fn updateCameras(app: *App) !void {
    var query_list = try app.world.queryIds(UpdateCameraQuery, null);
    defer query_list.deinit();

    for (query_list.items) |id| updateCamera(app, id) catch |err| switch (err) {
        error.InvalidCamera => continue,
        else => return err
    };
}

pub fn updateCamera(app: *App, id: EntityID) !void {
    const camera = app.world.matchComponents(id, UpdateCameraQuery)
        orelse return error.InvalidCamera;

    var projection_matrix = camera.projection_scale.mat4Scale(1);

    camera.view_projection_matrix.mulOf(
        &projection_matrix,
        camera.transform
    );

    camera.inverse_view_projection_matrix.inverseOf(camera.view_projection_matrix);

    try app.world.unsetFlag(id, "update_projection");
}
