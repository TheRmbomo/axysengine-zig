const std = @import("std");
const Allocator = std.mem.Allocator;

const gl = @import("gl");
const sdl = @import("sdl2");

const graphics = @import("../graphics/index.zig");

const EntityID = @import("../ecs/world.zig").EntityID;
const Rope = @import("../rope/Rope.zig");
const App = @import("index.zig").App;
const Cursor = @import("index.zig").Cursor;

const Editor = @This();

id: EntityID = undefined,
rope: Rope,
cursor: Cursor = .{},
font_size: f32 = 24,
font: graphics.Font,
text_color: sdl.Color,
text_surface: ?sdl.Surface,
lines: [][:0]const u8,
width: f32,

pub fn init(allocator: Allocator, font: graphics.Font, width: f32) !Editor {
    return .{
        .rope = try Rope.init(allocator, 64, ""),
        .font = font,
        .text_color = sdl.Color{ .r = 0xFF, .g = 0x00, .b = 0x00 },
        .text_surface = null,
        .lines = &[_][:0]const u8{},
        .width = width,
    };
}

pub fn insertText(editor: *Editor, app: *App, input_id: EntityID, text: []const u8) !void {
    std.debug.print("insert text\n", .{});

    const text_id = app.world.getComponent(input_id, EntityID, "text") orelse return;

    if (editor.cursor.len == 0) {
        try editor.rope.insert(app.allocator, text, editor.cursor.start);
        editor.cursor.start += text.len;
    } else {
        try editor.removeSelection(app.allocator);
        try editor.rope.insert(app.allocator, text, editor.cursor.start);
        editor.cursor.start += text.len;
    }

    try editor.update(app, text_id.*, input_id);
}

pub fn backspace(editor: *Editor, app: *App, input_id: EntityID) !void {
    const text_id = app.world.getComponent(input_id, EntityID, "text") orelse return;

    if (editor.cursor.len == 0) {
        if (editor.cursor.start == 0) return;

        try editor.rope.remove(app.allocator, editor.cursor.start - 1, 1);
        editor.cursor.start -= 1;
    } else try editor.removeSelection(app.allocator);

    try editor.update(app, text_id.*, input_id);
}

pub fn delete(editor: *Editor, app: *App, input_id: EntityID) !void {
    const text_id = app.world.getComponent(input_id, EntityID, "text") orelse return;

    if (editor.cursor.len == 0) {
        if (editor.cursor.start == editor.rope.len) return;

        try editor.rope.remove(app.allocator, editor.cursor.start, 1);
    } else try editor.removeSelection(app.allocator);

    try editor.update(app, text_id.*, input_id);
}

fn update(editor: *Editor, app: *App, text_id: EntityID, input_id: EntityID) !void {
    try editor.updateLines(app.allocator);
    try editor.rerenderText(app, text_id);
    try editor.updateCursor(app, input_id);
}

pub fn updateLines(editor: *Editor, allocator: Allocator) !void {
    std.debug.print("update lines\n", .{});
    const text = try editor.rope.print(allocator);
    defer allocator.free(text);

    std.debug.print("text \"{s}\"\n", .{text});

    const inv_size_ratio: f32 = editor.font.size / editor.font_size;
    editor.lines = try splitLines(allocator, editor.font, text, editor.width * inv_size_ratio);
    std.debug.print("lines \"{s}\"\n", .{editor.lines});
}

fn removeSelection(editor: *Editor, allocator: Allocator) !void {
    var istart: isize = @intCast(editor.cursor.start);
    istart += editor.cursor.len;
    editor.cursor.start = @intCast(@max(0, istart));

    try editor.rope.remove(allocator, editor.cursor.start, @abs(editor.cursor.len));
    editor.cursor.len = 0;
}

const Lines = std.ArrayListUnmanaged([:0]const u8);

fn splitLines(allocator: Allocator, font: graphics.Font, text: []const u8, max_length: f32) ![][:0]const u8 {
    var lines = Lines.empty;

    var n: usize = 0;

    for (0.., text) |i, c| switch (c) {
        '\n' => {
            const line = text[n..i];

            var j: usize = 0;

            var wrapped_line = try getLine(allocator, font, line, max_length);
            while (j + wrapped_line.len < line.len) {
                std.debug.print("1 wrapped line \"{s}\"\n", .{wrapped_line});
                j += wrapped_line.len;
                try lines.append(allocator, try allocator.dupeZ(u8, wrapped_line));
                wrapped_line = try getLine(allocator, font, wrapped_line, max_length);
            }
            std.debug.print("2 wrapped line \"{s}\"\n", .{wrapped_line});
            try lines.append(allocator, try allocator.dupeZ(u8, wrapped_line));

            n = i + 1;
        },
        else => continue,
    };

    if (n < text.len) {
        const line = text[n..];
        std.debug.print("3 last line \"{s}\"\n", .{line});

        var j: usize = 0;

        var wrapped_line = try getLine(allocator, font, line, max_length);
        while (j + wrapped_line.len < line.len) {
            std.debug.print("4 wrapped line \"{s}\"\n", .{wrapped_line});
            std.debug.assert(wrapped_line.len > 0);

            j += wrapped_line.len;
            try lines.append(allocator, try allocator.dupeZ(u8, wrapped_line));
            wrapped_line = try getLine(allocator, font, wrapped_line, max_length);
        }

        std.debug.print("5 wrapped line \"{s}\"\n", .{wrapped_line});
        try lines.append(allocator, try allocator.dupeZ(u8, wrapped_line));
    }

    return lines.toOwnedSlice(allocator);
}

fn getLine(allocator: Allocator, font: graphics.Font, text: []const u8, width: f32) ![]const u8 {
    std.debug.print("get line from \"{s}\" by width {d}\n", .{text, width});

    var min: usize = 0;
    var max: usize = text.len;

    while (min < max) {
        const mid: usize = @divFloor(min + max, 2);
        std.debug.print("min {d} | mid {d} | max {d}\n", .{min, mid, max});

        const line = try allocator.dupeZ(u8, text[0..mid + 1]);
        defer allocator.free(line);
        std.debug.print("6 line \"{s}\"\n", .{line});

        if (@as(f32, @floatFromInt((try font.sdl.sizeText(line)).width)) < width) {
            min = @min(mid + 1, max);
        } else {
            max = @max(mid - 1, min);
        }
    }

    const line = text[0..min];
    std.debug.print("7 line \"{s}\"\n", .{line});

    const line_z = try allocator.dupeZ(u8, line);
    defer allocator.free(line_z);

    const line_width: f32 = @floatFromInt((try font.sdl.sizeText(line_z)).width);
    std.debug.print("line width {d}\n", .{line_width});
    std.debug.assert(line_width <= width);

    return line;
}

fn rerenderText(editor: *Editor, app: *App, text_id: EntityID) !void {
    std.debug.print("rerender text\n", .{});

    const maybe_old_surface: ?sdl.Surface = editor.text_surface;
    defer if (maybe_old_surface) |old_surface| old_surface.destroy();

    const texture = app.world.getComponent(text_id, graphics.Texture, "texture");
    std.debug.print("texture {any}\n", .{texture});

    const scale = app.world.getComponent(editor.id, graphics.Vec2, "scale").?;
    const max_u31 = std.math.maxInt(u31);

    const maybe_text_object = try graphics.Text.create(
        app.allocator, editor.font, editor.font_size, editor.lines, editor.text_color,
        @intFromFloat(@min(scale.x, max_u31)), @intFromFloat(@min(scale.y, max_u31)),
        texture,
    );

    if (maybe_text_object) |text_object| {
        std.debug.print("add/update surface & texture\n", .{});
        editor.text_surface = text_object.surface;

        try app.world.setComponent(text_id, "texture", text_object.texture);
        std.debug.print("new texture {any}\n", .{app.world.getComponent(text_id, graphics.Texture, "texture")});
    } else {
        std.debug.print("remove surface & texture\n", .{});
        editor.text_surface = null;
        try app.world.removeComponent(text_id, graphics.Texture, "texture");
    }

    app.world.setFlag(text_id, "update_transform") catch {};
}

pub fn updateCursor(editor: *Editor, app: *App, input_id: EntityID) !void {
    const input = app.world.matchComponents(input_id, struct{
        translate: *graphics.Vec3,
        cursor: *EntityID,
        text: *EntityID,
    }).?;

    // const text_scale = app.world.getComponent(input.text.*, graphics.Vec2, "scale").?;
    const cursor_translate = app.world.getComponent(input.cursor.*, graphics.Vec3, "translate").?;
    const cursor = editor.cursor;

    const cursor_end: usize = @max(cursor.start, @as(usize, @intCast(@as(i128, @intCast(cursor.start)) +| cursor.len)));
    const text_string: [:0]const u8 = try editor.rope.printRangeZ(app.allocator, 0, cursor_end);
    defer app.allocator.free(text_string);

    // 0x.F46508DFF = 0.179 / 0.1875
    // 0.1875 = (editor.font_size = 24) / (editor.font.size = 128)
    // 0.179 found through trial & error after using the above ratio alone resulted in drift beyond the text.
    // What is the source of the discrepancy?
    const size_ratio_fix: f32 = 0x.F46508DFF;

    const size_ratio: f32 = editor.font_size / editor.font.size * size_ratio_fix;

    const cursor_line: []const u8 = switch (editor.lines.len) {
        0 => &.{},
        else => editor.lines[editor.lines.len - 1],
    };

    const cursor_line_z = try app.allocator.dupeZ(u8, cursor_line);
    defer app.allocator.free(cursor_line_z);

    const cursor_line_width = @floor(@as(f32, @floatFromInt((try editor.font.sdl.sizeText(cursor_line_z)).width)) * size_ratio);

    cursor_translate.* = input.translate.*;
    // cursor_translate.x += 8 + raw_rendered_width / surface_width * text_entity.scale.x;
    cursor_translate.x += 8 + cursor_line_width;
    cursor_translate.y += 8 + @as(f32, @floatFromInt(@as(c_int, @intCast(editor.lines.len -| 1)) * editor.font.line_skip)) * size_ratio;

    app.world.setFlag(input.cursor.*, "update_transform") catch {};
}
