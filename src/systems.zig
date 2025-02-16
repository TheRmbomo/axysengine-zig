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

const CameraQuery = struct {
	view_projection_matrix: glm.Mat4,
};

const TransformQuery = struct{
	translate: glm.Vec2,
	transform: glm.Mat4,
	needs_update: bool,
};

pub fn updateTransform(app: *App, _: u64) !void {
	var query_list = try app.world.query(TransformQuery, null);
	defer query_list.deinit();

	for (query_list.items(.data)) |data| if (data.needs_update.*) {
		const transform: *glm.Mat4 = data.transform;
		data.needs_update.* = false;
		transform.* = .identity;
		transform.mulWith(&glm.Mat4.translate(data.translate.x, data.translate.y, 0));
	};
}

pub fn updateCamera(app: *App, _: u64) !void {
	if (app.camera.first) |camera_node| {
		const camera_entity: Entity(Camera) = camera_node.data;
		const camera: world.PointerFields(Camera) = camera_entity.toPtrFields();

		// camera.get(.view_projection_matrix).mulOf(
		// camera.data.projection_matrix,
		// camera.data.transform,
		// );
		// camera.data.get(.inverse_view_projection_matrix).inverseOf(
		// camera.data.get(.view_projection_matrix)
		// );

		camera.needs_update.* = false;
		camera.view_projection_matrix.mulOf(camera.projection_matrix, camera.transform);
		camera.inverse_view_projection_matrix.inverseOf(camera.view_projection_matrix);
	}

// if (app.world.querySingle(struct {
// projection_matrix: glm.Mat4,
// transform: glm.Mat4,
// view_projection_matrix: glm.Mat4,
// inverse_view_projection_matrix: glm.Mat4,
// needs_update: bool,
// }, null)) |camera| if (camera.data.needs_update.*) {
// camera.data.needs_update.* = false;
// camera.data.view_projection_matrix.mulOf(camera.data.projection_matrix, camera.data.transform);
// camera.data.inverse_view_projection_matrix.inverseOf(camera.data.view_projection_matrix);
// };
}

pub fn render(app: *App, _: u64) !void {
	gl.clear(.{ .color = true, .depth = true });

	const maybe_camera = app.world.querySingle(CameraQuery, null);

	var query_list = try app.world.query(struct {
		geometry: Geometry,
		primitive_type: gl.PrimitiveType,
		shader: Shader,

		transform: glm.Mat4,
		color: glm.Vec3,
	}, null);
	defer query_list.deinit();

	for (query_list.items(.data)) |data| {
		const shader: *Shader = data.shader;
		if (shader.locations.len < 2) { continue; }

		gl.useProgram(shader.program);

		if (maybe_camera) |camera| {
			const vp: *glm.Mat4 = camera.data.view_projection_matrix;
			const transform: *glm.Mat4 = data.transform;

			gl.uniformMatrix4fv(shader.locations[0], false, &[_][4][4]f32{
				vp.mul(transform).data
			});
		}

		gl.uniform3fv(shader.locations[1], &[_][3]f32{ data.color.toArray() });
		gl.bindVertexArray(data.geometry.vao);
		gl.drawArrays(data.primitive_type.*, 0, data.geometry.vertices);
	}
}

pub fn swapWindow(app: *App, _: u64) !void {
	sdl.gl.swapWindow(app.window.first.?.data.get(.window).*);
}

const CollideQuery = struct{
	translate: glm.Vec2,
	collides: bool,
	collision_local_radius_sq: f32,
};

const HoverQuery = struct{
	hovered: void,
};

pub fn findIntersections(app: *App) !void {
	const window: Entity(Window) = app.window.first.?.data;
	const f_w: f32 = @floatFromInt(window.get(.width).*);
	const f_h: f32 = @floatFromInt(window.get(.height).*);

	var point4 = glm.Vec4{
		.x = 2 * app.mouse.x / f_w - 1,
		.y = 1 - 2 * app.mouse.y / f_h,
		.z = 0, .w = 1,
	};

	const camera: Entity(Camera) = app.camera.first.?.data;
	camera.get(.inverse_view_projection_matrix).mul4x1With(&point4);

	var query_list = try app.world.query(CollideQuery, HoverQuery);
	defer query_list.deinit();

	for (query_list.items(.data), query_list.items(.id)) |data, id| {
		if (!data.collides.*) continue;

		var point = point4.vec2();
		point.subWith(data.translate);
		if (point.len2() <= data.collision_local_radius_sq.*) {
			if (app.world.getComponent(id, glm.Vec3, "color")) |color| {
				color.* = .blue;
			}
			// setComponent changes archetypes and makes pointers invalid. How to counter that?
			try app.world.setComponent(id, "hovered", {});
		}
	}

	var hover_query_list = try app.world.query(HoverQuery, null);
	defer hover_query_list.deinit();

	for (hover_query_list.items(.id)) |id| {
		if (app.world.getComponent(id, bool, "collides")) |collides| {
			if (!collides.*) {
				try app.world.removeComponent(id, void, "hovered");
				continue;
			}
		}

		if (app.world.matchComponents(id, struct {
			translate: *glm.Vec2,
			collision_local_radius_sq: *f32,
			color: ?*glm.Vec3,
		})) |hovered| {
			var point = point4.vec2();
			point.subWith(hovered.translate);
			if (point.len2() > hovered.collision_local_radius_sq.*) {
				if (hovered.color) |color| {
					color.* = .white;
				}
				// removeComponent changes archetypes and makes pointers invalid. How to counter that?
				try app.world.removeComponent(id, void, "hovered");
			}
		}
	}
}
