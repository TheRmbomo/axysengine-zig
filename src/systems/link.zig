const std = @import("std");

const graphics = @import("../graphics/index.zig");

const App = @import("../app/index.zig").App;
const EntityID = @import("../ecs/world.zig").EntityID;
const Link = @import("../app/Link.zig").Link;

const TransformQuery = @import("transform.zig").TransformQuery;

const LinkStrokeQuery = struct{
    link: *const App.LinkPtr,
    update_link: void,

    translate: *graphics.Vec3,
    rotate: *f32,
    scale: *graphics.Vec2,
    local_translate: *graphics.Vec2,

    camera: *EntityID,

    node_a: *?EntityID,
    node_b: *?EntityID,
    arrow_a: *EntityID,
    arrow_b: *EntityID,
};

const ArrowTransform = struct{
    translate: *graphics.Vec3,
    rotate: *f32,
    scale: *graphics.Vec2,
    local_translate: *graphics.Vec2,
};

pub fn updateLinks(app: *App) !void {
    var link_stroke_list = app.world.queryIds(LinkStrokeQuery, null) catch return;
    defer link_stroke_list.deinit();

    for (link_stroke_list.items) |stroke_id| {
        const stroke = app.world.matchComponents(stroke_id, LinkStrokeQuery) orelse continue;
        const arrow_a_id = stroke.arrow_a.*;
        const arrow_b_id = stroke.arrow_b.*;

        const begin_translate: graphics.Vec2 =
            if (stroke.node_a.*) |node_a|
                if (app.world.getComponent(node_a, graphics.Vec3, "translate")) |translate|
                    translate.vec2()
                else return
            else return;

        const end_translate: graphics.Vec2 = (
            if (stroke.node_b.*) |node_b|
            if (app.world.getComponent(node_b, graphics.Vec3, "translate")) |translate|
            translate.vec2()
            else null
            else null
        ) orelse try app.screenToCamera(stroke.camera.*, app.mouse);

        const delta = end_translate.sub(&begin_translate);
        const d_len = delta.len();
        const radians: f32 = -std.math.atan2(delta.y, delta.x);

        // 0x.15 : preference
        const begin_radius = 0.5 + 0x.15;
        const end_radius = 0.5 + 0x.15;

        const begin_factor: f32 = begin_radius/d_len;
        const end_factor: f32 = end_radius/d_len;

        const begin_edge = delta.mulScalar(begin_factor);
        const end_edge = delta.mulScalar(end_factor);

        var stroke_translate = begin_translate;
        stroke_translate.addWith(&begin_edge);
        stroke_translate.addWith(&end_translate);
        stroke_translate.subWith(&end_edge);
        stroke_translate.mulWithScalar(0.5);
        stroke.translate.x = stroke_translate.x;
        stroke.translate.y = stroke_translate.y;

        const stroke_length = @max(0, d_len - begin_radius - end_radius);
        const scale_factor = (@abs(stroke_length/0.5) - @abs(stroke_length/0.5 - 1.0) + 1.0) / 2.0;

        // 0x.0C : preference
        stroke.scale.* = .{ .x = stroke_length, .y = 0x.0C * scale_factor };

        stroke.rotate.* = radians;

        // 0.25 : preference
        const arrow_scale_factor = 0.25 * scale_factor;
        const normalized_delta = delta.mulScalar(1/d_len);

        if (app.world.matchComponents(arrow_a_id, ArrowTransform)) |arrow_a| {
            var arrow_a_translate = normalized_delta;
            arrow_a_translate.mulWithScalar(begin_radius);
            arrow_a_translate.addWith(&begin_translate);
            arrow_a.translate.x = arrow_a_translate.x;
            arrow_a.translate.y = arrow_a_translate.y;

            arrow_a.scale.* = .{ .x = arrow_scale_factor, .y = arrow_scale_factor };
            arrow_a.rotate.* = radians - std.math.pi/2.0;
            arrow_a.local_translate.* = .{ .x = 0, .y = -arrow_scale_factor };
        }

        if (app.world.matchComponents(arrow_b_id, ArrowTransform)) |arrow_b| {
            var arrow_b_translate = normalized_delta;
            arrow_b_translate.mulWithScalar(end_radius);
            arrow_b_translate.negate();
            arrow_b_translate.addWith(&end_translate);
            arrow_b.translate.x = arrow_b_translate.x;
            arrow_b.translate.y = arrow_b_translate.y;

            arrow_b.scale.* = .{ .x = arrow_scale_factor, .y = arrow_scale_factor };
            arrow_b.rotate.* = radians + std.math.pi/2.0;
            arrow_b.local_translate.* = .{ .x = 0, .y = -arrow_scale_factor };
        }

        try app.world.unsetFlag(stroke_id, "update_link");
        try app.world.setFlag(stroke_id, "update_transform");

        try app.world.setFlag(arrow_a_id, "update_transform");
        try app.world.setFlag(arrow_b_id, "update_transform");
    }
}
