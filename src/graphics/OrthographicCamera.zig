const graphics = @import("index.zig");

translate: graphics.Vec3 = .zero,
rotate: f32 = 0,
scale: graphics.Vec2 = .one,
local_translate: graphics.Vec2 = .zero,
transform: graphics.Mat4 = .identity,
inverse_transform: graphics.Mat4 = .identity,
update_transform: void = {},

projection_scale: graphics.Vec2,
view_projection_matrix: graphics.Mat4 = .identity,
inverse_view_projection_matrix: graphics.Mat4 = .identity,
update_projection: void = {},
