const std = @import("std");

const gl = @import("gl");
const sdl = @import("sdl2");

const App = @import("app.zig").App;
const Camera = @import("app.zig").Camera;
const Window = @import("app.zig").Window;
const Entity = @import("ecs/entity.zig").Entity;
const world = @import("ecs/world.zig");
const Geometry = @import("gl/geometry.zig").Geometry;
const glm = @import("glm/index.zig");

pub const Shader = struct {
	program: gl.Program,
	locations: []const ?u32,
};

const TransformQuery = struct{
	translate: *glm.Vec2,
	transform: *glm.Mat4,
	update_transform: *bool,
};

pub fn updateTransform(app: *App, _: u64) !void {
	var query_list = try app.world.query(TransformQuery, null);
	defer query_list.deinit();

	for (query_list.items) |data| if (data.update_transform.*) {
		const transform: *glm.Mat4 = data.transform;
		data.update_transform.* = false;
		transform.* = .identity;
		transform.mulWith(&data.translate.mat4(0));
	};
}

pub fn updateCamera(app: *App, _: u64) !void {
	if (app.camera.first) |camera_node| {
		if (app.world.matchComponents(camera_node.data.id, struct{
			update_projection: *bool,
			transform: *glm.Mat4,
			projection_matrix: *glm.Mat4,
			view_projection_matrix: *glm.Mat4,
			inverse_view_projection_matrix: *glm.Mat4,
		})) |camera| {
			camera.update_projection.* = false;
			camera.view_projection_matrix.mulOf(camera.projection_matrix, camera.transform);
			camera.inverse_view_projection_matrix.inverseOf(camera.view_projection_matrix);
		}
	}
}

pub fn render(app: *App, _: u64) !void {
	gl.clear(.{ .color = true, .depth = true });

	const camera = app.camera.first.?.data;

	var query_list = try app.world.query(struct {
		geometry: *Geometry,
		primitive_type: *gl.PrimitiveType,
		shader: *Shader,

		transform: *glm.Mat4,
		color: *glm.Vec3,
	}, null);
	defer query_list.deinit();

	for (query_list.items) |data| {
		if (data.shader.locations.len < 2) { continue; }

		gl.useProgram(data.shader.program);
		gl.uniformMatrix4fv(data.shader.locations[0], false, &[_][4][4]f32{
			camera.get(.view_projection_matrix).mul(data.transform).data
		});
		gl.uniform3fv(data.shader.locations[1], &[_][3]f32{ data.color.toArray() });
		gl.bindVertexArray(data.geometry.vao);
		gl.drawArrays(data.primitive_type.*, 0, data.geometry.vertices);
	}
}

pub fn swapWindow(app: *App, _: u64) !void {
	sdl.gl.swapWindow(app.window.first.?.data.get(.window).*);
}

const CollideQuery = struct{
	id: world.EntityID,
	translate: *glm.Vec2,
	collides: *bool,
	collision_local_radius_sq: *f32,
};

pub const HoverQuery = struct{
	id: world.EntityID,
	hovered: void,
};

pub const HeldQuery = struct{
	id: world.EntityID,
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
			// setComponent changes archetypes and makes pointers invalid. How to counter that?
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
