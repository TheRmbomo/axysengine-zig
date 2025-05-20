const std = @import("std");

const sdl = @import("sdl2");

const App = @import("../app/index.zig").App;
const Cursor = @import("../app/index.zig").Cursor;
const Link = @import("../app/Link.zig").Link;
const EntityID = @import("../ecs/world.zig").EntityID;
const GlText = @import("../gl/text.zig");
const glm = @import("../glm/index.zig");
const Rope = @import("../Rope.zig");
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

pub fn updateTextBoxes(app: *App) !void {
    var list = app.world.queryIds(TextBoxQuery, null) catch return;
    defer list.deinit();

    for (list.items) |id| {
        if (!app.world.hasFlag(id, "update_transform")) continue;

        const input = app.world.matchComponents(id, TextBoxQuery) orelse continue;
        const text_entity = app.world.matchComponents(input.text.*, struct{
            rope: *Rope,
            cursor: *Cursor,
            font: *GlText.Font,
            text: ?*sdl.Surface,
            translate: *glm.Vec3,
            scale: *glm.Vec2,
        }) orelse continue;

        text_entity.translate.* = input.translate.*;
        text_entity.translate.x += 8;
        text_entity.translate.y += 8;

        app.world.setFlag(input.text.*, "update_transform") catch {};

        const cursor_translate = app.world.getComponent(input.cursor.*, glm.Vec3, "translate") orelse return;
        const text_surface = text_entity.text orelse {
            cursor_translate.* = input.translate.*;
            cursor_translate.x += 8;
            cursor_translate.y += 8;
            app.world.setFlag(input.cursor.*, "update_transform") catch {};
            return;
        };

        const start = text_entity.cursor.start - @as(usize, @intCast(@abs(@min(0, text_entity.cursor.len))));
        const n = @abs(text_entity.cursor.len);

        const text_string: [:0]const u8 = try text_entity.rope.printRangeZ(app.allocator, 0, start + n);
        defer app.allocator.free(text_string);

        const size = try text_entity.font.sdl.sizeText(text_string);
        cursor_translate.* = input.translate.*;
        cursor_translate.x += 8 + @as(f32, @floatFromInt(size.width)) / @as(f32, @floatFromInt(text_surface.ptr.w)) * text_entity.scale.x;
        cursor_translate.y += 8;

        app.world.setFlag(input.cursor.*, "update_transform") catch {};
    }
}
