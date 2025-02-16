const std = @import("std");
const sdl = @import("sdl2");

pub const Gesture = enum {
	mouse_left_down,
	mouse_left_click,
	mouse_left_hold,
	mouse_right_down,
	mouse_right_click,
	mouse_right_hold,
};

pub fn handleMouseButton(
	button: sdl.MouseButton,
	state: sdl.MouseButtonEvent.ButtonState,
	last_pressed_ptr: ?*?error{Unsupported}!std.time.Instant,
) ?Gesture {
	return switch (button) {
		.left => switch (state) {
			.pressed => {
				last_pressed_ptr.?.* = std.time.Instant.now();
				return .mouse_left_down;
			},
			.released => {
				if (last_pressed_ptr.?.*) |last_pressed_err| {
					const last_pressed = last_pressed_err catch return null;
					const now = std.time.Instant.now() catch return null;

					if (now.since(last_pressed) < 200 * 1e6) return .mouse_left_click
					else return .mouse_left_hold;
				} else return .mouse_left_click;
			},
		},
		.right => switch (state) {
			.pressed => {
				last_pressed_ptr.?.* = std.time.Instant.now();
				return .mouse_right_down;
			},
			.released => {
				if (last_pressed_ptr.?.*) |last_pressed_err| {
					const last_pressed = last_pressed_err catch return null;
					const now = std.time.Instant.now() catch return null;

					if (now.since(last_pressed) < 200 * 1e6) return .mouse_right_click
					else return .mouse_right_hold;
				} else return .mouse_right_click;
			},
		},
		else => null
	};
}
