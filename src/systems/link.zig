const std = @import("std");

const App = @import("../app/index.zig").App;
const EntityID = @import("../ecs/world.zig").EntityID;
const glm = @import("../glm/index.zig");
const Link = @import("../app/link.zig").Link;
const TransformQuery = @import("transform.zig").TransformQuery;

const LinkStrokeQuery = struct{
    link: *const App.LinkPtr,
    update_link: void,

    translate: *glm.Vec2,
    rotate: *f32,
    scale: *glm.Vec2,
    local_translate: *glm.Vec2,

    camera: *EntityID,

    node_a: *?EntityID,
    node_b: *?EntityID,
    arrow_a: *EntityID,
    arrow_b: *EntityID,
};

const ArrowTransform = struct{
    translate: *glm.Vec2,
    rotate: *f32,
    scale: *glm.Vec2,
    local_translate: *glm.Vec2,
};

pub fn updateLinks(app: *App) !void {
    var link_stroke_list = app.world.queryIds(LinkStrokeQuery, null) catch return;
    defer link_stroke_list.deinit();

    for (link_stroke_list.items) |link_id| {
        const link = app.world.matchComponents(link_id, LinkStrokeQuery) orelse continue;
        const arrow_a_id = link.arrow_a.*;
        const arrow_b_id = link.arrow_b.*;

        const begin_translate: glm.Vec2 =
            if (link.node_a.*) |node_a|
                if (app.world.getComponent(node_a, glm.Vec2, "translate")) |translate|
                    translate.*
                else return
            else return;

        const end_translate: glm.Vec2 = (
            if (link.node_b.*) |node_b|
            if (app.world.getComponent(node_b, glm.Vec2, "translate")) |translate| translate.*
            else null
            else null
        ) orelse try app.screenToCamera(link.camera.*, app.mouse);

        const delta = end_translate.sub(&begin_translate);
        const d_len = delta.len();
        const radians: f32 = -std.math.atan2(delta.y, delta.x);

        const begin_radius = 0.5 + 0x.15;
        const end_radius = 0.5 + 0x.15;

        const begin_factor: f32 = begin_radius/d_len;
        const end_factor: f32 = end_radius/d_len;
    
        const begin_edge = delta.mulScalar(begin_factor);
        const end_edge = delta.mulScalar(end_factor);

        link.translate.* = begin_translate;
        link.translate.addWith(&begin_edge);
        link.translate.addWith(&end_translate);
        link.translate.subWith(&end_edge);
        link.translate.mulWithScalar(0.5);

        const stroke_length = @max(0, d_len - begin_radius - end_radius);
        const scale_factor = (@abs(stroke_length/0.5) - @abs(stroke_length/0.5 - 1.0) + 1.0) / 2.0;

        link.scale.* = .{ .x = stroke_length, .y = 0x.0C * scale_factor };

        link.rotate.* = radians;
        
        // 0.25 : preference
        const arrow_scale_factor = 0.25 * scale_factor;
        const normalized_delta = delta.mulScalar(1/d_len);

        if (app.world.matchComponents(arrow_a_id, ArrowTransform)) |arrow_a| {
			arrow_a.translate.* = normalized_delta;
            arrow_a.translate.mulWithScalar(begin_radius);
            arrow_a.translate.addWith(&begin_translate);
            arrow_a.scale.* = .{ .x = arrow_scale_factor, .y = arrow_scale_factor };
            arrow_a.rotate.* = radians - std.math.pi/2.0;
            arrow_a.local_translate.* = .{ .x = 0, .y = -arrow_scale_factor };
        }

        if (app.world.matchComponents(arrow_b_id, ArrowTransform)) |arrow_b| {
			arrow_b.translate.* = normalized_delta;
            arrow_b.translate.mulWithScalar(end_radius);
            arrow_b.translate.negate();
            arrow_b.translate.addWith(&end_translate);
            arrow_b.scale.* = .{ .x = arrow_scale_factor, .y = arrow_scale_factor };
            arrow_b.rotate.* = radians + std.math.pi/2.0;
            arrow_b.local_translate.* = .{ .x = 0, .y = -arrow_scale_factor };
        }

        try app.world.unsetFlag(link_id, "update_link");
        try app.world.setFlag(link_id, "update_transform");

        try app.world.setFlag(arrow_a_id, "update_transform");
        try app.world.setFlag(arrow_b_id, "update_transform");
    }
}
