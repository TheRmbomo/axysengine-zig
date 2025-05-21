const std = @import("std");

const graphics = @import("graphics/index.zig");

const App = @import("app/index.zig").App;
const EntityID = @import("ecs/world.zig").EntityID;

pub const SpringContext = struct{
    entity_id: EntityID,
    postUpdate: *const fn (*const @This(), *App, f32) error{OutOfMemory}!void,
};

pub fn updateSpringContextTransform(ctx: *const SpringContext, app: *App, _: f32) !void {
    try app.world.setFlag(ctx.entity_id, "update_transform");
}

pub fn updateSpringContextProjection(ctx: *const SpringContext, app: *App, _: f32) !void {
    try app.world.setFlag(ctx.entity_id, "update_projection");
}

pub const SpringRestBehavior = enum{
    remain,
    delete,
};

pub const spring_constant: f32 = 128;
pub const spring_damping: f32 = 2*@sqrt(spring_constant);

pub fn Spring(comptime T: type) type {
    return struct{
        spring_target: EntityID,
        rest_behavior: SpringRestBehavior = .delete,
        field: []const u8,
        rest_target: T,
        velocity: T,
        type_context: SpringTypeContext,
    };
}

pub const SpringQuery = struct{
    id: EntityID,
    spring_target: *EntityID,
    rest_behavior: *SpringRestBehavior,
    field: *[]const u8,
    type_context: *SpringTypeContext,
    ctx: ?*SpringContext,
};

pub fn getSpring(app: *App, entity: EntityID, comptime T: type, field: []const u8) ?SpringQuery {
    const spring = app.world.queryWhereOne(SpringQuery, .{
        .spring_target = entity,
        .field = field,
    }) orelse return null;

    if (!app.world.hasComponent(spring.id, T, "rest_target"))
        return null;

    return spring;
}

pub fn setSpring(
    app: *App, entity: EntityID, field: []const u8,
    rest_target: anytype, velocity: @TypeOf(rest_target),
    type_ctx: SpringTypeContext,
    maybe_ctx: ?SpringContext,
) !?EntityID {
    if (!app.world.hasComponent(entity, @TypeOf(rest_target), field)) return null;

    if (getSpring(app, entity, @TypeOf(rest_target), field)) |spring| {
        try app.world.setComponent(spring.id, "rest_target", rest_target);
        return spring.id;
    } else {
        const spring = try app.world.newEntity(Spring(@TypeOf(rest_target)){
            .spring_target = entity,
            .field = @as([]const u8, field),
            .rest_target = rest_target,
            .velocity = velocity,
            .type_context = type_ctx,
        });
        errdefer _ = app.world.remove(spring);

        if (maybe_ctx) |ctx| try app.world.setComponent(spring, "ctx", ctx);
        return spring;
    }
}

pub fn updateSprings(app: *App, dt: f32) !void {
    var query_list = try app.world.query(SpringQuery, null);
    defer query_list.deinit();

    for (query_list.items) |spring| {
        try spring.type_context.update(&spring, app, dt);
        if (spring.ctx) |ctx| try ctx.postUpdate(ctx, app, dt);
        try spring.type_context.cleanup(&spring, app);
    }
}

pub const SpringTypeContext = struct {
    update: *const fn (*const SpringQuery, *App, f32) error{OutOfMemory}!void,
    cleanup: *const fn (*const SpringQuery, *App) error{OutOfMemory}!void,
};

pub const springVec2Context = SpringTypeContext{
    .update = struct{
        pub fn update(spring: *const SpringQuery, app: *App, dt: f32) error{OutOfMemory}!void {
            const component = app.world.getComponent(
                spring.spring_target.*, graphics.Vec2, spring.field.*
            ) orelse {
                _ = app.world.remove(spring.id);
                return;
            };

            const spring_data = app.world.matchComponents(spring.id, struct{
                velocity: *graphics.Vec2,
                rest_target: *graphics.Vec2,
            }) orelse {
                _ = app.world.remove(spring.id);
                return;
            };

            var x = spring_data.rest_target.sub(component);
            x.mulWithScalar(spring_constant);

            var damping = spring_data.velocity.*;
            damping.mulWithScalar(spring_damping);

            x.subWith(&damping);

            var acceleration = x;
            acceleration.mulWithScalar(dt);
            spring_data.velocity.addWith(&acceleration);

            var velocity = spring_data.velocity.*;
            velocity.mulWithScalar(dt);
            component.addWith(&velocity);
        }
    }.update,
    .cleanup = struct{
        pub fn cleanup(spring: *const SpringQuery, app: *App) error{OutOfMemory}!void {
            const component = app.world.getComponent(
                spring.spring_target.*, graphics.Vec2, spring.field.*
            ) orelse {
                _ = app.world.remove(spring.id);
                return;
            };

            const spring_data = app.world.matchComponents(spring.id, struct{
                velocity: *graphics.Vec2,
                rest_target: *graphics.Vec2,
            }) orelse {
                _ = app.world.remove(spring.id);
                return;
            };

            const eps = 0.0001;
            if (
                spring.rest_behavior.* == .delete
                and spring_data.velocity.len2() <= eps
                and component.sub(spring_data.rest_target).len2() <= eps
            ) {
                std.debug.print("remove spring {s}\n", .{spring.field.*});
                _ = app.world.remove(spring.id);
            }
        }
    }.cleanup,
};
