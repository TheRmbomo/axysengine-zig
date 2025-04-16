const std = @import("std");

const App = @import("../app/index.zig").App;
const EntityID = @import("../ecs/world.zig").EntityID;
const glm = @import("../glm/index.zig");
const Link = @import("../app/link.zig").Link;
const TransformQuery = @import("transform.zig").TransformQuery;

const TextBoxQuery = struct{
    text_box: void,
    cursor: *EntityID,

    translate: *glm.Vec3,
};

const Cursor = struct{
    translate: *glm.Vec3,
};

pub fn updateTextBoxes(app: *App) void {
    var list = app.world.queryIds(TextBoxQuery, null) catch return;
    defer list.deinit();

    for (list.items) |id| {
        const text_box = app.world.matchComponents(id, TextBoxQuery) orelse continue;
        
        if (app.world.matchComponents(text_box.cursor.*, Cursor)) |cursor| {
            if (app.world.hasFlag(id, "update_transform")) {
                cursor.translate.* = text_box.translate.*;
                cursor.translate.x += 8;
                cursor.translate.y += 8;

                app.world.setFlag(text_box.cursor.*, "update_transform") catch {};
            }
        }
    }
}
