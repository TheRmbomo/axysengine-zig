const std = @import("std");

const App = @import("index.zig").App;
const link = @import("link.zig");

pub const Node = struct{
    type: Type = .label,

    links: std.DoublyLinkedList(link.LinkEnd) = .{},

    ptr: *App.NodeNode,

    pub const Type = enum{
        label,
        text,
    };
};
