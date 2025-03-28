const std = @import("std");

const gl = @import("gl");
const sdl = @import("sdl2");

const App = @import("app.zig").App;
const Camera = @import("app.zig").OrthoCamera;
const Window = @import("app.zig").Window;
const world = @import("ecs/world.zig");
const EntityID = @import("ecs/world.zig").EntityID;
const Geometry = @import("gl/geometry.zig").Geometry;
const glm = @import("glm/index.zig");

const SwapCameraKey = "swap_camera";

pub fn changeCameras(app: *App, id: EntityID, target_camera: EntityID) !void {
    // _ = target_camera;
    if (app.world.getComponent(id, EntityID, SwapCameraKey)) |swap_camera| {
        // _ = swap_camera;
        try returnFromModal(app, id, target_camera, swap_camera.*);
    } else if (app.world.getComponent(id, EntityID, "camera")) |camera| {
        // _ = camera;
        try moveToModal(app, id, target_camera, camera.*);
    }
}

fn moveToModal(app: *App, id: EntityID, modal_camera: EntityID, world_camera: EntityID) !void {
    try app.world.setComponent(id, SwapCameraKey, world_camera);
    errdefer app.world.removeComponent(id, EntityID, SwapCameraKey) catch {};

    // _ = modal_camera;
    try app.world.setComponent(id, "camera", modal_camera);
    errdefer app.world.setComponent(id, "camera", world_camera) catch {};

    const translate = app.world.getComponent(id, glm.Vec2, "translate") orelse return error.MissingComponent;
    const scale = app.world.getComponent(id, glm.Vec2, "scale") orelse return error.MissingComponent;

    const cache = try app.world.newEntity(.{
        .translate = translate.*,
        .scale = scale.*,
    });
    errdefer _ = app.world.remove(cache);

    const w_w: f32 = @floatFromInt(app.window.width);
    const w_h: f32 = @floatFromInt(app.window.height);
    translate.* = .{ .x = w_w / 2, .y = w_h / 2 };
    const size: f32 = @min(w_w, w_h) * 0.8;
    scale.* = .{ .x = size, .y = size };

    try app.world.setFlag(id, "update_transform");
    try app.world.setComponent(id, "swap_id", cache);
    errdefer app.world.removeComponent(id, EntityID, "swap_id") catch {};
    try app.world.unsetFlag(id, "holdable");
    errdefer app.world.setFlag(id, "holdable") catch {};
}

fn returnFromModal(app: *App, id: EntityID, modal_camera: EntityID, world_camera: EntityID) !void {
    try app.world.removeComponent(id, EntityID, SwapCameraKey);
    errdefer app.world.setComponent(id, SwapCameraKey, world_camera) catch {};

    try app.world.setComponent(id, "camera", world_camera);
    errdefer app.world.setComponent(id, "camera", modal_camera) catch {};

    const swap_id_ptr = app.world.getComponent(id, EntityID, "swap_id") orelse return error.MissingComponent;
    var swap_id = swap_id_ptr.*;

    const current_translate = app.world.getComponent(id, glm.Vec2, "translate") orelse return error.MissingComponent;
    const current_scale = app.world.getComponent(id, glm.Vec2, "scale") orelse return error.MissingComponent;

    const target_translate = app.world.getComponent(swap_id, glm.Vec2, "translate") orelse return error.MissingComponent;
    const target_scale = app.world.getComponent(swap_id, glm.Vec2, "scale") orelse return error.MissingComponent;

    try app.world.setComponent(id, "translate", target_translate.*);
    errdefer app.world.setComponent(id, "translate", current_translate.*) catch {};
    try app.world.setComponent(id, "scale", target_scale.*);
    errdefer app.world.setComponent(id, "scale", current_scale.*) catch {};

    try app.world.setFlag(id, "update_transform");
    try app.world.setFlag(id, "holdable");
    errdefer app.world.unsetFlag(id, "holdable") catch {};

    try app.world.removeComponent(id, EntityID, "swap_id");
    errdefer app.world.setComponent(id, "swap_id", swap_id) catch {};

    _ = app.world.remove(swap_id);
    errdefer {
        swap_id = app.world.newEntity(.{
            .translate = target_translate.*,
            .scale = target_scale.*,
        });
    }
}

// pub fn startCameraInterpolation(app: *App, entity_id: EntityID, target_camera_id: EntityID) !void {
//     const entity = app.world.matchComponents(entity_id, struct{
//         translate: *glm.Vec2,
//         scale: *glm.Vec2,
//         transform: *glm.Mat4,
//         inverse_transform: *glm.Mat4,
//         camera: *EntityID,
//     }) orelse return;
//
//     const source_camera = app.world.matchComponents(entity.camera.*, struct{
//         translate: *glm.Vec2,
//         scale: *glm.Vec2,
//         transform: *glm.Mat4,
//         inverse_transform: *glm.Mat4,
//         projection_scale: *glm.Vec2,
//         view_projection_matrix: *glm.Mat4,
//         inverse_view_projection_matrix: *glm.Mat4,
//     }) orelse return;
//
//     const target_camera = app.world.matchComponents(target_camera_id, struct{
//         translate: *glm.Vec2,
//         scale: *glm.Vec2,
//         transform: *glm.Mat4,
//         inverse_transform: *glm.Mat4,
//         projection_scale: *glm.Vec2,
//         view_projection_matrix: *glm.Mat4,
//         inverse_view_projection_matrix: *glm.Mat4,
//     }) orelse return;
//
//     const entity_cache = try app.world.newEntity(.{
//         .target_item = entity_id,
//         .translate = entity.translate.*,
//         .scale = entity.scale.*,
//         .camera = entity.camera.*,
//     });
//     errdefer _ = app.world.remove(entity_cache);
//
//     // const entity_interp = try app.world.newEntity(.{
//     // .interpolation = {},
//     // .target_item = entity_id,
//     //
//     // .translate = entity.translate.*,
//     // .scale = entity.scale.*,
//     // .transform = entity.transform.*,
//     // .inverse_transform = entity.inverse_transform.*,
//     // .update_transform = {},
//     // });
//     // errdefer _ = app.world.remove(entity_interp.id);
//
//     const interpolation_camera = try app.world.newEntity(.{
//         .translate = source_camera.translate.*,
//         .scale = source_camera.scale.*,
//         .transform = source_camera.transform.*,
//         .inverse_transform = source_camera.inverse_transform.*,
//         .update_transform = {},
//
//         .projection_scale = source_camera.projection_scale.*,
//         .view_projection_matrix = source_camera.view_projection_matrix.*,
//         .inverse_view_projection_matrix = source_camera.inverse_view_projection_matrix.*,
//         .update_projection = {},
//     });
//     errdefer _ = app.world.remove(interpolation_camera);
//
//     const update_entity_transform = springs.SpringContext{
//         .entity_id = entity_id,
//         .postUpdate = springs.updateSpringContextTransform,
//     };
//
//     const update_camera_transform = springs.SpringContext{
//         .entity_id = interpolation_camera,
//         .postUpdate = springs.updateSpringContextTransform,
//     };
//
//     const update_camera_projection = springs.SpringContext{
//         .entity_id = interpolation_camera,
//         .postUpdate = springs.updateSpringContextProjection,
//     };
//
//     const w_w: f32 = @floatFromInt(app.window.width);
//     const w_h: f32 = @floatFromInt(app.window.height);
//     const size: f32 = @min(w_w, w_h) * 0.8;
//
//     const spring_entity_translate = try springs.setSpring(
//         app, entity_id, "translate", glm.Vec2{
//             .x = w_w/2,
//             .y = w_h/2,
//         }, .zero,
//         springs.springVec2Context,
//         update_entity_transform
//     );
//     errdefer { if (spring_entity_translate) |spring| _ = app.world.remove(spring); }
//
//     const spring_entity_scale = try springs.setSpring(
//         app, entity_id, "scale", glm.Vec2{
//             .x = size,
//             .y = size,
//         }, .zero,
//         springs.springVec2Context,
//         update_entity_transform
//     );
//     errdefer { if (spring_entity_scale) |spring| _ = app.world.remove(spring); }
//
//     const spring_camera_translate = try springs.setSpring(
//         app, interpolation_camera, "translate", target_camera.translate.*, .zero,
//         springs.springVec2Context,
//         update_camera_transform
//     );
//     errdefer { if (spring_camera_translate) |spring| _ = app.world.remove(spring); }
//
//     const spring_camera_scale = try springs.setSpring(
//         app, interpolation_camera, "scale", target_camera.scale.*, .zero, 
//         springs.springVec2Context,
//         update_camera_transform
//     );
//     errdefer { if (spring_camera_scale) |spring| _ = app.world.remove(spring); }
//
//     const spring_camera_projection_scale = try springs.setSpring(
//         app, interpolation_camera, "projection_scale", target_camera.projection_scale.*, .zero,
//         springs.springVec2Context,
//         update_camera_projection
//     );
//     errdefer { if (spring_camera_projection_scale) |spring| _ = app.world.remove(spring); }
//
//     if (app.world.hasFlag(entity_id, "holdable")) {
//         try app.world.unsetFlag(entity_id, "holdable");
//         try app.world.unsetFlag(entity_id, "held");
//         try app.world.setFlag(entity_id, "reset_holdable");
//     }
//
//     // try app.world.setComponent(entity_id, "interpolation", entity_interp);
//     try app.world.setComponent(entity_id, "camera", interpolation_camera);
// }
