const std = @import("std");
const Allocator = std.mem.Allocator;

const gl = @import("gl");
const sdl = @import("sdl2");

const graphics = @import("../graphics/index.zig");

const EntityID = @import("../ecs/world.zig").EntityID;
const Rope = @import("../Rope.zig");
const App = @import("index.zig").App;
const Cursor = @import("index.zig").Cursor;

const EditorQuery = struct{
    id: EntityID,
    rope: *Rope,
    cursor: *Cursor,
    font: *graphics.Font,
    text_color: *sdl.Color,
    text: ?*sdl.Surface,
    texture: ?*graphics.Texture,
    scale: *graphics.Vec2,
};

pub fn insertCharacter(app: *App, input_id: EntityID, text: []const u8) !void {
    const input_scale = app.world.getComponent(input_id, graphics.Vec2, "scale") orelse return;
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

    try rerenderText(app, editor, input_scale.x);
    app.world.setFlag(text_id.*, "update_transform") catch {};

    try updateCursor(app, input_id);
}

pub fn backspace(app: *App, input_id: EntityID) !void {
    const input_scale = app.world.getComponent(input_id, graphics.Vec2, "scale") orelse return;
    const text_id = app.world.getComponent(input_id, EntityID, "text") orelse return;
    const editor = app.world.matchComponents(text_id.*, EditorQuery) orelse return;

    const rope = editor.rope;
    const cursor = editor.cursor;

    if (cursor.len == 0) {
        if (cursor.start == 0) return;

        try rope.remove(app.allocator, cursor.start - 1, 1);
        cursor.start -= 1;
    } else try removeSelection(app.allocator, rope, cursor);

    try rerenderText(app, editor, input_scale.x);
    app.world.setFlag(text_id.*, "update_transform") catch {};

    try updateCursor(app, input_id);
}

pub fn delete(app: *App, input_id: EntityID) !void {
    const input_scale = app.world.getComponent(input_id, graphics.Vec2, "scale") orelse return;
    const text_id = app.world.getComponent(input_id, EntityID, "text") orelse return;
    const editor = app.world.matchComponents(text_id.*, EditorQuery) orelse return;

    const rope = editor.rope;
    const cursor = editor.cursor;

    if (cursor.len == 0) {
        if (cursor.start == rope.len) return;

        try rope.remove(app.allocator, cursor.start, 1);
    } else try removeSelection(app.allocator, rope, cursor);

    try rerenderText(app, editor, input_scale.x);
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

fn rerenderText(app: *App, editor: EditorQuery, side_length: f32) !void {
    const new_text = try editor.rope.printZ(app.allocator);
    defer app.allocator.free(new_text);

    const maybe_old_surface: ?sdl.Surface = if (editor.text) |text| text.* else null;
    defer if (maybe_old_surface) |old_surface| old_surface.destroy();

    const maybe_text_object: ?graphics.Text = try if (editor.texture) |texture|
        graphics.Text.modify(
            editor.font.*, new_text, editor.text_color.*,
            @intFromFloat(side_length), @intFromFloat(side_length),
            texture,
        ) else
        graphics.Text.create(
            editor.font.*, new_text, editor.text_color.*,
            @intFromFloat(side_length), @intFromFloat(side_length),
        );

    if (maybe_text_object) |text_object| {
        if (editor.text) |text_surface| {
            text_surface.* = text_object.surface;
        } else {
            try app.world.setComponent(editor.id, "text", text_object.surface);
        }
        
        if (editor.texture == null) {
            try app.world.setComponent(editor.id, "texture", text_object.texture);
        }
    } else {
        if (editor.text != null) {
            try app.world.removeComponent(editor.id, sdl.Surface, "text");
        }

        if (editor.texture != null) {
            try app.world.removeComponent(editor.id, graphics.Texture, "texture");
        }
    }
}

pub fn updateCursor(app: *App, input_id: EntityID) !void {
    const input = app.world.matchComponents(input_id, struct{
        translate: *graphics.Vec3,
        cursor: *EntityID,
        text: *EntityID,
    }) orelse return;

    const editor = app.world.matchComponents(input.text.*, struct{
        rope: *Rope,
        cursor: *Cursor,
        font: *graphics.Font,
        text: ?*sdl.Surface,
        scale: *graphics.Vec2,
    }) orelse return;

    const cursor_translate = app.world.getComponent(input.cursor.*, graphics.Vec3, "translate") orelse return;

    const cursor = editor.cursor;

    const text_surface = editor.text orelse {
        cursor_translate.* = input.translate.*;
        cursor_translate.x += 8;
        cursor_translate.y += 8;
        app.world.setFlag(input.cursor.*, "update_transform") catch {};
        return;
    };

    var istart: isize = @intCast(cursor.start);
    istart += cursor.len;
    const start: usize = @intCast(@max(0, istart));

    const n = @abs(editor.cursor.len);

    const text_string: [:0]const u8 = try editor.rope.printRangeZ(app.allocator, 0, start + n);
    defer app.allocator.free(text_string);

    const size = try editor.font.sdl.sizeText(text_string);

    cursor_translate.* = input.translate.*;
    cursor_translate.x += 8 + @as(f32, @floatFromInt(size.width)) / @as(f32, @floatFromInt(text_surface.ptr.w)) * editor.scale.x;
    cursor_translate.y += 8;
    app.world.setFlag(input.cursor.*, "update_transform") catch {};
}
