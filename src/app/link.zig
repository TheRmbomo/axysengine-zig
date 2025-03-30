const std = @import("std");

const App = @import("index.zig").App;
const Node = @import("node.zig").Node;
const EntityID = @import("../ecs/world.zig").EntityID;

pub const Link = struct{
    id: EntityID,
    end_a: ?*App.LinkEndNode = null,
    end_b: ?*App.LinkEndNode = null,

    pub fn destroy(
        self: App.LinkPtr,
        link_end_node_allocator: *std.heap.MemoryPool(App.LinkEndNode),
        link_allocator: *std.heap.MemoryPool(Link),
    ) void {
        if (self.end_a) |end_a| {
            _ = end_a.data.node.links.remove(end_a);
            link_end_node_allocator.destroy(end_a);
        }

        if (self.end_b) |end_b| {
            _ = end_b.data.node.links.remove(end_b);
            link_end_node_allocator.destroy(end_b);
        }

        link_allocator.destroy(self);
    }
};

pub const LinkEnd = struct{
    type: Type,

    link: *Link,
    node: *Node,

    pub const Type = enum{
        none, in, out,
    };
};
