const std = @import("std");
const Allocator = std.mem.Allocator;

const gl = @import("gl");
const sdl = @import("sdl2");

const EntityID = @import("../ecs/world.zig").EntityID;
const GlText = @import("../gl/text.zig");
const glm = @import("../glm/index.zig");
const Rope = @import("../Rope.zig");
const App = @import("./index.zig").App;
const Cursor = @import("./index.zig").Cursor;

const EditorQuery = struct{
    id: EntityID,
    rope: *Rope,
    cursor: *Cursor,
    font: *sdl.ttf.Font,
    text_color: *sdl.Color,
    text: ?*sdl.Surface,
    texture: *const gl.Texture,
    scale: *glm.Vec2,
};

// const Direction = enum{ right, left, down, up };

// pub fn moveCursor(app: *App, input_id: EntityID, direction: Direction) !void {
//     const text_id = app.world.getComponent(input_id, EntityID, "text") orelse return;
//     if (app.world.matchComponents(text_id.*, struct{
//         rope: *Rope,
//         cursor: *Cursor,
//         font: *sdl.ttf.Font,
//     })) |text_entity| switch (direction) {
//         .right => {
//
//         },
//         .left => {
//             if (text_entity.cursor.start + text_entity.cursor.len == 0) return;
//         },
//         .down => {},
//         .up => {
//             if (text_entity.cursor.start + text_entity.cursor.len == 0) return;
//         },
//     };
// }

pub fn insertCharacter(app: *App, input_id: EntityID, text: []const u8) !void {
    const text_id = app.world.getComponent(input_id, EntityID, "text") orelse return;
    const editor = app.world.matchComponents(text_id.*, EditorQuery) orelse return;

    const rope = editor.rope;
    const cursor = editor.cursor;

    if (editor.cursor.len == 0) {
        try rope.insert(app.allocator, text, cursor.start);
        cursor.start += text.len;
    } else {
        try removeSelection(app.allocator, rope, cursor);
        try rope.insert(app.allocator, text, cursor.start);
        cursor.start += text.len;
    }

    try rerenderText(app, editor);
    app.world.setFlag(text_id.*, "update_transform") catch {};

    try updateCursor(app, input_id);
}

pub fn backspace(app: *App, input_id: EntityID) !void {
    const text_id = app.world.getComponent(input_id, EntityID, "text") orelse return;
    const editor = app.world.matchComponents(text_id.*, EditorQuery) orelse return;

    const rope = editor.rope;
    const cursor = editor.cursor;

    if (cursor.len == 0) {
        if (cursor.start == 0) return;

        try rope.remove(app.allocator, cursor.start - 1, 1);
        cursor.start -= 1;
    } else try removeSelection(app.allocator, rope, cursor);

    try rerenderText(app, editor);
    app.world.setFlag(text_id.*, "update_transform") catch {};

    try updateCursor(app, input_id);
}

pub fn delete(app: *App, input_id: EntityID) !void {
    const text_id = app.world.getComponent(input_id, EntityID, "text") orelse return;
    const editor = app.world.matchComponents(text_id.*, EditorQuery) orelse return;

    const rope = editor.rope;
    const cursor = editor.cursor;

    if (cursor.len == 0) {
        if (cursor.start == rope.len) return;

        try rope.remove(app.allocator, cursor.start, 1);
    } else try removeSelection(app.allocator, rope, cursor);

    try rerenderText(app, editor);
    app.world.setFlag(text_id.*, "update_transform") catch {};

    try updateCursor(app, input_id);
}

fn removeSelection(allocator: Allocator, rope: *Rope, cursor: *Cursor) !void {
    var istart: isize = @intCast(cursor.start);
    istart += cursor.len;
    cursor.start = @intCast(@max(0, istart));

    try rope.remove(allocator, cursor.start, @abs(cursor.len));
    cursor.len = 0;
}

fn rerenderText(app: *App, editor: EditorQuery) !void {
    const new_text = try editor.rope.printZ(app.allocator);
    defer app.allocator.free(new_text);

    const maybe_old_surface: ?sdl.Surface = if (editor.text) |text| text.* else null;

    const maybe_new_text_object = try GlText.modifyText(
        editor.font.*, new_text, editor.text_color.*, editor.texture.*,
    );

    if (maybe_new_text_object) |new_text_object| {
        editor.scale.x = new_text_object.aspect * 24.0;
        if (editor.text) |text_surface| {
            text_surface.* = new_text_object.surface;
        } else {
            try app.world.setComponent(editor.id, "text", new_text_object.surface);
        }
    } else {
        editor.scale.x = 0;
        try app.world.removeComponent(editor.id, sdl.Surface, "text");
    }

    if (maybe_old_surface) |old_surface| old_surface.destroy();
}

pub fn updateCursor(app: *App, input_id: EntityID) !void {
    const input = app.world.matchComponents(input_id, struct{
        translate: *glm.Vec3,
        cursor: *EntityID,
        text: *EntityID,
    }) orelse return;
    const text_entity = app.world.matchComponents(input.text.*, struct{
        rope: *Rope,
        cursor: *Cursor,
        font: *sdl.ttf.Font,
        text: ?*sdl.Surface,
        scale: *glm.Vec2,
    }) orelse return;
    const cursor_translate = app.world.getComponent(input.cursor.*, glm.Vec3, "translate") orelse return;

    const cursor = text_entity.cursor;

    const text_surface = text_entity.text orelse {
        cursor_translate.* = input.translate.*;
        cursor_translate.x += 8;
        cursor_translate.y += 8;
        app.world.setFlag(input.cursor.*, "update_transform") catch {};
        return;
    };

    var istart: isize = @intCast(cursor.start);
    istart += cursor.len;
    const start: usize = @intCast(@max(0, istart));

    const n = @abs(text_entity.cursor.len);

    const text_string: [:0]const u8 = try text_entity.rope.printRangeZ(app.allocator, 0, start + n);
    defer app.allocator.free(text_string);

    const size = try text_entity.font.sizeText(text_string);

    cursor_translate.* = input.translate.*;
    cursor_translate.x += 8 + @as(f32, @floatFromInt(size.width)) / @as(f32, @floatFromInt(text_surface.ptr.w)) * text_entity.scale.x;
    cursor_translate.y += 8;
    app.world.setFlag(input.cursor.*, "update_transform") catch {};
}
