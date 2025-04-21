pub const app = @import("../app/index.zig");
pub const ecs = @import("../ecs/index.zig");
pub const gl = @import("../gl/index.zig");
pub const glm = @import("../glm/index.zig");
pub const createActiveLink = @import("./link.zig").createActiveLink;
pub const createNode = @import("./node.zig").createNode;
pub const createShape = @import("./shape.zig").createShape;
pub const createSquare = @import("./square.zig").createSquare;
pub const createText = @import("./text.zig").createText;
pub const createTextBox = @import("./textBox.zig").createTextBox;

pub fn squareCollision(_: *app.App, _: ecs.EntityID, point: glm.Vec2) bool {
    return point.x <= 0.5 and point.x >= -0.5 and point.y <= 0.5 and point.y >= -0.5;
}
