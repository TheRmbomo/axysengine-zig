const std = @import("std");

const graphics = @import("index.zig");

const AABB2 = @This();

x: Range = .{},
y: Range = .{},

pub const Range = struct{
    min: f32 = std.math.inf(f32),
    max: f32 = -std.math.inf(f32),

    pub fn add(self: *const Range, c: f32) Range {
        return .{
            .min = self.min + c,
            .max = self.max + c
        };
    }

    pub fn addWith(self: *Range, c: f32) void {
        self.min += c;
        self.max += c;
    }

    pub fn sweep(self: *const Range, c: f32) Range {
        return .{
            .min = @min(self.min, self.min + c),
            .max = @max(self.max, self.max + c)
        };
    }

    pub fn sweepWith(self: *Range, c: f32) void {
        self.min = @min(self.min, self.min + c);
        self.max = @max(self.max, self.max + c);
    }

    pub fn growWith(self: *Range, c: f32) void {
        self.min = @min(self.min - c, self.max);
        self.max = @max(self.max + c, self.min);
    }

    pub fn floor(self: *const Range) struct{i64, i64} {
        return .{ @intCast(@floor(self.min)), @intCast(@floor(self.max)) };
    }

    pub fn format(
        self: @This(),
        comptime _: []const u8,
        _: std.fmt.FormatOptions,
        writer: anytype,
    ) !void {
        _ = try writer.print("[{d:0<.2}:{d:0<.2}]", .{self.min, self.max});
        std.debug.print("", .{});
    }
};

pub const empty = AABB2{};

const stride = graphics.Primitive.stride(2);

pub fn loadPrimitive(self: *AABB2, primitive: graphics.Primitive) void {
    std.debug.assert(primitive.dimensions == 2);

    for (0..primitive.array.len / stride) |i| for (0..2) |d| {
        const v = primitive.array[i*stride + d];
        switch (d) {
            0 => {
                if (v < self.x.min) self.x.min = v;            
                if (v > self.x.max) self.x.max = v;
            },
            1 => {
                if (v < self.y.min) self.y.min = v;
                if (v > self.y.max) self.y.max = v;
            },
        }
    };
}

pub fn add(self: *const AABB2, v: *const graphics.Vec2) AABB2 {
    return .{
        .x = self.x.add(v.x),
        .y = self.y.add(v.y),
    };
}

pub fn addWith(self: *AABB2, v: *const graphics.Vec2) void {
    self.x.addWith(v.x);
    self.y.addWith(v.y);
}

pub fn addWithScalar(self: *AABB2, c: f32) void {
    self.x.addWith(c);
    self.y.addWith(c);
}

pub fn sweep(self: *const AABB2, v: *const graphics.Vec2) AABB2 {
    return .{
        .x = self.x.sweep(v.x),
        .y = self.y.sweep(v.y),
    };
}

pub fn sweepWith(self: *AABB2, v: *const graphics.Vec2) void {
    self.x.sweepWith(v.x);
    self.y.sweepWith(v.y);
}

pub fn size(self: *const AABB2) graphics.Vec2 {
    return .{
        .x = self.x.max - self.x.min,
        .y = self.y.max - self.y.min,
    };
}

pub fn center(self: *const AABB2) graphics.Vec2 {
    return .{
        .x = (self.x.max + self.x.min)/2,
        .y = (self.y.max + self.y.min)/2,
    };
}

pub fn min(self: *const AABB2) graphics.Vec2 {
    return .{ .x = self.x.min, .y = self.y.min };
}

pub fn max(self: *const AABB2) graphics.Vec2 {
    return .{ .x = self.x.max, .y = self.y.max };
}

// Represents % of overlap with respect to the initial area's size as a float from -inf to 1
// Any size of 0 will return 1
pub fn overlap(a: *const AABB2, b: *const AABB2) graphics.Vec2 {                            
    const s = a.size();
    return .{
        .x = if (s.x == 0) 1 else (@min(a.x.max, b.x.max) - @max(a.x.min, b.x.min)) / s.x,
        .y = if (s.y == 0) 1 else (@min(a.y.max, b.y.max) - @max(a.y.min, b.y.min)) / s.y,
    };
}

pub fn format(
    self: @This(),
    comptime _: []const u8,
    _: std.fmt.FormatOptions,
    writer: anytype,
) !void {
    _ = try writer.print("AABB2{{{any}, {any}}}", .{self.x, self.y});
}
