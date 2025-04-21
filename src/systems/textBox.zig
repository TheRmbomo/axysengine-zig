const std = @import("std");

const App = @import("../app/index.zig").App;
const EntityID = @import("../ecs/world.zig").EntityID;
const glm = @import("../glm/index.zig");
const Link = @import("../app/Link.zig").Link;
const TransformQuery = @import("transform.zig").TransformQuery;

const TextBoxQuery = struct{
    text_box: void,
    cursor: *EntityID,
    text: *EntityID,

    translate: *glm.Vec3,
};

const Child = struct{
    translate: *glm.Vec3,
};

pub fn updateTextBoxes(app: *App) void {
    var list = app.world.queryIds(TextBoxQuery, null) catch return;
    defer list.deinit();

    for (list.items) |id| {
        const text_box = app.world.matchComponents(id, TextBoxQuery) orelse continue;
        
        if (app.world.matchComponents(text_box.cursor.*, Child)) |cursor| {
            if (app.world.hasFlag(id, "update_transform")) {
                cursor.translate.* = text_box.translate.*;
                cursor.translate.x += 8;
                cursor.translate.y += 8;

                app.world.setFlag(text_box.cursor.*, "update_transform") catch {};
            }
        }

        if (app.world.matchComponents(text_box.text.*, Child)) |text_entity| {
            if (app.world.hasFlag(id, "update_transform")) {
                text_entity.translate.* = text_box.translate.*;
                text_entity.translate.x += 8;
                text_entity.translate.y += 8;

                app.world.setFlag(text_box.text.*, "update_transform") catch {};
            }
        }
    }
}
