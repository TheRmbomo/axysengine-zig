const std = @import("std");

const gl = @import("gl");
const sdl = @import("sdl2");

const App = @import("app.zig").App;
const Camera = @import("app.zig").Camera;
const Window = @import("app.zig").Window;
const Entity = @import("ecs/entity.zig").Entity;
const world = @import("ecs/world.zig");
const EntityID = @import("ecs/world.zig").EntityID;
const Geometry = @import("gl/geometry.zig").Geometry;
const glm = @import("glm/index.zig");

pub const Shader = struct {
	program: gl.Program,
	locations: []const ?u32,
};

const TransformQuery = struct{
	id: EntityID,
	translate: *glm.Vec2,
	scale: *glm.Vec2,
	transform: *glm.Mat4,
	update_transform: *bool,
};

pub fn updateTransforms(app: *App) !void {
	var query_list = try app.world.query(TransformQuery, null);
	defer query_list.deinit();

	for (query_list.items) |data| if (data.update_transform.*) {
		const transform: *glm.Mat4 = data.transform;
		data.update_transform.* = false;
		transform.* = .identity;
		transform.mulWith(&data.translate.mat4Translate(0));
		transform.mulWith(&data.scale.mat4Scale(1));

		if (app.world.getComponent(data.id, glm.Vec2, "local_translate")) |local_translate| {
			transform.mulWith(&local_translate.mat4Translate(0));
		}
	};
}

pub const SpringRestBehavior = enum{
	remain,
	delete,
};

const spring_constant: f32 = 16;
const spring_damping: f32 = 2*@sqrt(spring_constant);

pub const Spring = struct{
	spring_target: EntityID,
	rest_behavior: SpringRestBehavior = .delete,
	field: []const u8,
	velocity: glm.Vec2 = .zero,
};

pub fn updateSprings(app: *App, dt: u64) !void {
	const dt_s = @as(f32, @floatFromInt(dt))/std.time.ns_per_s;

	var query_list = try app.world.query(struct{
		id: EntityID,
		spring_target: *EntityID,
		rest_behavior: *SpringRestBehavior,
		field: *[]const u8,
		velocity: *glm.Vec2,
	}, null);
	defer query_list.deinit();

	for (query_list.items) |spring| {
		if (app.world.getComponent(spring.spring_target.*, glm.Vec2, spring.field.*)) |component| {
			var x = component.sub(&.zero);
			x.negate();
			x.mulWithScalar(spring_constant);

			var damping = spring.velocity.*;
			damping.negate();
			damping.mulWithScalar(spring_damping);

			x.addWith(&damping);

			var acceleration = x;
			acceleration.mulWithScalar(dt_s);
			spring.velocity.addWith(&acceleration);

			var velocity = spring.velocity.*;
			velocity.mulWithScalar(dt_s);
			component.addWith(&velocity);
			
			if (app.world.getComponent(spring.spring_target.*, bool, "update_transform")) |ut| {
				ut.* = true;
			}

			const eps = std.math.floatEps(f32);
			if (
				spring.rest_behavior.* == .delete
				and spring.velocity.len2() <= 8 * eps
				and component.len2() <= 8 * eps
			) {
				_ = app.world.remove(spring.id);
			}
		} else {
			_ = app.world.remove(spring.id);
		}
	}
}

pub fn updateCamera(app: *App) !void {
	var query_list = try app.world.query(struct{
		update_projection: *bool,
		transform: *glm.Mat4,
		projection_matrix: *glm.Mat4,
		view_projection_matrix: *glm.Mat4,
		inverse_view_projection_matrix: *glm.Mat4,
	}, null);
	defer query_list.deinit();

	for (query_list.items) |camera| {
		camera.update_projection.* = false;
		camera.view_projection_matrix.mulOf(camera.projection_matrix, camera.transform);
		camera.inverse_view_projection_matrix.inverseOf(camera.view_projection_matrix);
	}
}

pub fn render(app: *App) !void {
	gl.clear(.{ .color = true, .depth = true });

	var query_list = try app.world.query(struct {
		geometry: *Geometry,
		primitive_type: *gl.PrimitiveType,
		shader: *Shader,

		camera: *EntityID,
		transform: *glm.Mat4,
		color: *glm.Vec3,
	}, null);
	defer query_list.deinit();

	for (query_list.items) |data| {
		if (data.shader.locations.len < 2) { continue; }

		if (app.world.matchComponents(data.camera.*, struct{
			view_projection_matrix: *glm.Mat4,
		})) |camera| {
			gl.useProgram(data.shader.program);
			gl.uniformMatrix4fv(data.shader.locations[0], false, &[_][4][4]f32{
				camera.view_projection_matrix.mul(data.transform).data
			});
			gl.uniform3fv(data.shader.locations[1], &[_][3]f32{ data.color.toArray() });
			gl.bindVertexArray(data.geometry.vao);
			gl.drawArrays(data.primitive_type.*, 0, data.geometry.vertices);
		}
	}
}

pub fn swapWindow(app: *App) !void {
	sdl.gl.swapWindow(app.window.first.?.data.get(.window).*);
}

const CollideQuery = struct{
	id: EntityID,
	translate: *glm.Vec2,
	collides: *bool,
	collision_local_radius_sq: *f32,
};

pub const HoverQuery = struct{
	id: EntityID,
	hovered: void,
};

pub const HeldQuery = struct{
	id: EntityID,
	held: void,
};

pub fn findIntersections(app: *App) !void {
	if (app.world.querySingle(HeldQuery, null) != null) return;

	const world_point = app.screenToWorld(app.mouse);

	var query_list = try app.world.query(CollideQuery, HoverQuery);
	defer query_list.deinit();

	for (query_list.items) |data| {
		if (!data.collides.*) continue;

		var point = world_point;
		point.subWith(data.translate);
		if (point.len2() <= data.collision_local_radius_sq.*) {
			if (app.world.getComponent(data.id, glm.Vec3, "color")) |color| {
				color.* = .blue;
			}
			try app.world.setComponent(data.id, "hovered", {});
		}
	}

	var hover_query_list = try app.world.query(HoverQuery, null);
	defer hover_query_list.deinit();

	for (hover_query_list.items) |data| {
		if (app.world.getComponent(data.id, bool, "collides")) |collides| {
			if (!collides.*) {
				try app.world.removeComponent(data.id, void, "hovered");
				continue;
			}
		}

		if (app.world.matchComponents(data.id, struct{
			translate: *glm.Vec2,
			collision_local_radius_sq: *f32,
			color: ?*glm.Vec3,
			held: ?void,
		})) |hovered| {
			var point = world_point;
			point.subWith(hovered.translate);
			if (point.len2() > hovered.collision_local_radius_sq.*) {
				if (hovered.color) |color| {
					color.* = .white;
				}
				// removeComponent changes archetypes and makes pointers invalid. How to counter that?
				try app.world.removeComponent(data.id, void, "hovered");
			}
		}
	}
}

pub fn updateHeld(app: *App) !void {
	if (app.mouse_dragging_left) {
		var held_query_list = try app.world.query(HeldQuery, null);
		defer held_query_list.deinit();

		for (held_query_list.items) |held| {
			if (app.world.matchComponents(held.id, struct{
				update_transform: *bool,
				translate: *glm.Vec2,
				hold_offset: *glm.Vec2,
			})) |held_data| {
				var new_position = app.screenToWorld(app.mouse);
				new_position.addWith(held_data.hold_offset);
				held_data.translate.* = new_position;
				held_data.update_transform.* = true;
			}
		}
	}
}
