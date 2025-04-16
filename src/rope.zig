const std = @import("std");

const Allocator = std.mem.Allocator;

// Binary tree for efficient mutable text storage for text editors
pub const Rope = struct {
    leaf_size: u8 = 64,

    counter: Id,
    root: Id,
    nodes: Nodes,

    const Id = u32;
    pub const Nodes = std.AutoHashMapUnmanaged(Id, Node);

    pub const Node = struct {
        weight: usize,
        left: ?Id,
        right: ?Id,
        text: [*]const u8,

        pub fn len(nodes: Nodes, maybe_id: ?Id) usize {
            if (maybe_id) |id| {
                if (nodes.get(id)) |node| {
                    if (node.left == null and node.right == null) return node.weight;
                    return Node.len(node.left, nodes) + Node.len(node.right, nodes);
                }
            }
            return 0;
        }

        pub fn print(allocator: Allocator, nodes: Nodes, text_array: *std.ArrayListUnmanaged(u8), maybe_id: ?Id) !void {
            if (maybe_id) |id| {
                if (nodes.get(id)) |node| {
                    if (node.left == null and node.right == null) {
                        try text_array.appendSlice(allocator, node.text[0..node.weight]);
                    } else {
                        try Node.print(allocator, nodes, text_array, node.left);
                        try Node.print(allocator, nodes, text_array, node.right);
                    }
                }
            }
        }
    };

    pub fn init(allocator: Allocator, leaf_size: u8, text: []const u8) !@This() {
        var rope = Rope{
            .leaf_size = leaf_size,
            .counter = 0,
            .nodes = .empty,
            .root = undefined,
        };
        rope.root = try rope.build(allocator, text);
        return rope;
    }

    pub fn deinit(self: *@This(), allocator: Allocator) void {
        self.nodes.deinit(allocator);
    }

    fn newId(self: *@This()) u32 {
        defer self.counter += 1;
        return self.counter;
    }

    fn build(self: *@This(), allocator: Allocator, text_chunk: []const u8) !Id {
        if (text_chunk.len <= self.leaf_size) {
            const id = self.newId();
            try self.nodes.put(allocator, id, .{
                .weight = text_chunk.len,
                .left = null,
                .right = null,
                .text = @ptrCast(text_chunk),
            });
            return id;
        } else {
            const half = @divFloor(text_chunk.len, 2);
            const left_leaves: usize = @divFloor(half + self.leaf_size - 1, self.leaf_size);
            const divider = left_leaves*self.leaf_size;

            const left_text = text_chunk[0..divider];
            const right_text = text_chunk[divider..text_chunk.len];

            const id = self.newId();
            try self.nodes.put(allocator, id, .{
                .weight = left_text.len,
                .left = try self.build(allocator, left_text),
                .right = try self.build(allocator, right_text),
                .text = undefined,
            });
            return id;
        }
    }

    pub fn len(self: *const @This()) usize {
        return Node.len(self.nodes, self.root);
    }

    pub fn print(self: *const @This(), allocator: Allocator) ![]const u8 {
        var text_array = std.ArrayListUnmanaged(u8).empty;
        try Node.print(allocator, self.nodes, &text_array, self.root);
        return text_array.toOwnedSlice(allocator);
    }

    pub fn printZ(self: *const @This(), allocator: Allocator) ![:0]const u8 {
        var text_array = std.ArrayListUnmanaged(u8).empty;
        try Node.print(allocator, self.nodes, &text_array, self.root);
        return text_array.toOwnedSliceSentinel(allocator, 0);
    }
};

test Rope {
    const allocator = std.testing.allocator;

    {
        var rope = try Rope.init(allocator, 64, "");
        defer rope.deinit(allocator);
        try std.testing.expectEqual(1, rope.nodes.count());
    }

    {
        var rope = try Rope.init(allocator, 64, "abcd" ** 16);
        defer rope.deinit(allocator);
        try std.testing.expectEqual(1, rope.nodes.count());
    }

    {
        var rope = try Rope.init(allocator, 64, "abcd" ** 16 ++ "z");
        defer rope.deinit(allocator);
        try std.testing.expectEqual(3, rope.nodes.count());
    }
}
