const std = @import("std");

const App = @import("index.zig").App;
const Link = @import("Link.zig");

type: Type = .label,
links: std.DoublyLinkedList(Link.LinkEnd) = .{},
ptr: *App.NodeNode,

pub const Type = enum {
    label,
    text,
};

pub fn removeLink(self: *@This(), link: Link) void {
    if (link.end_a) |end| self.links.remove(end);
    if (link.end_b) |end| self.links.remove(end);
}
