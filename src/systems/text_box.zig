const std = @import("std");

const sdl = @import("sdl2");

const graphics = @import("../graphics/index.zig");
const Editor = @import("../app/Editor.zig");

const App = @import("../app/index.zig").App;
const Cursor = @import("../app/index.zig").Cursor;
const Link = @import("../app/Link.zig").Link;
const EntityID = @import("../ecs/world.zig").EntityID;
const Rope = @import("../rope/Rope.zig");

const TransformQuery = @import("transform.zig").TransformQuery;

const TextBoxQuery = struct{
    text_box: void,
    text: *EntityID,

    translate: *graphics.Vec3,
};

const Child = struct{
    translate: *graphics.Vec3,
};

pub fn updateTextBoxes(app: *App) !void {
    var list = app.world.queryIds(TextBoxQuery, null) catch return;
    defer list.deinit();

    for (list.items) |input_id| {
        if (!app.world.hasFlag(input_id, "update_transform")) continue;

        const input = app.world.matchComponents(input_id, TextBoxQuery).?;

        const text_entity = app.world.matchComponents(input.text.*, struct{
            editor: *App.Editor,
            translate: *graphics.Vec3,
            scale: *graphics.Vec2,
        }).?;

        text_entity.translate.* = input.translate.*;
        text_entity.translate.x += 8;
        text_entity.translate.y += 8;

        app.world.setFlag(input.text.*, "update_transform") catch {};

        try text_entity.editor.updateCursor(app, input_id);
    }
}
