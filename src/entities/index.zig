const graphics = @import("../graphics/index.zig");
const ecs = @import("../ecs/index.zig");

const App = @import("../app/App.zig");

pub const createActiveLink = @import("link.zig").createActiveLink;
pub const createNode = @import("node.zig").createNode;
pub const createShape = @import("shape.zig").createShape;
pub const createSquare = @import("square.zig").createSquare;
pub const createText = @import("text.zig").createText;
pub const createTextBox = @import("text_box.zig").createTextBox;

pub fn squareCollision(_: *App, _: ecs.EntityID, point: graphics.Vec2) bool {
    return point.x <= 0.5 and point.x >= -0.5 and point.y <= 0.5 and point.y >= -0.5;
}
