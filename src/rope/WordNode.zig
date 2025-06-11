const std = @import("std");
const Allocator = std.mem.Allocator;

const Id = @import("index.zig").Id;
const LeafSize = @import("index.zig").LeafSize;
const InternalNode = @import("index.zig").InternalNode;

const Leaf = @import("WordLeaf.zig");

const Node = @This();
pub const Nodes = std.AutoHashMapUnmanaged(Id, Node);

weight: usize,
data: union(enum) {
    internal: InternalNode,
    leaf: Leaf,
},

pub fn len(nodes: Nodes, id: Id) usize {
    if (nodes.get(id)) |node| return switch (node.data) {
        .internal => |internal| Node.len(nodes, internal.left) + Node.len(nodes, internal.right),
        .leaf => node.weight,
    };
    return 0;
}

pub fn print(allocator: Allocator, capacity: LeafSize, nodes: Nodes, text_array: *std.ArrayListUnmanaged(u8), id: Id) !void {
    if (nodes.get(id)) |node| switch (node.data) {
        .internal => |internal| {
            try Node.print(allocator, capacity, nodes, text_array, internal.left);
            try Node.print(allocator, capacity, nodes, text_array, internal.right);
        },
        .leaf => |leaf| try leaf.print(allocator, capacity, @truncate(node.weight), text_array),
    };
}

pub fn printRange(
    allocator: Allocator, capacity: LeafSize, nodes: Nodes, text_array: *std.ArrayListUnmanaged(u8), id: Id,
    index: usize, n: usize,
) !void {
    if (nodes.get(id)) |node| switch (node.data) {
        .internal => |internal| {
            if (index < node.weight) {
                try Node.printRange(allocator, capacity, nodes, text_array, internal.left, index, n);

                if (index + n > node.weight) {
                    try Node.printRange(allocator, capacity, nodes, text_array, internal.right, 0, index + n - node.weight);
                }
            } else {
                try Node.printRange(allocator, capacity, nodes, text_array, internal.right, index - node.weight, n);
            }
        },
        .leaf => |leaf| {
            try leaf.printRange(allocator, capacity, @truncate(node.weight), text_array, @truncate(index), @truncate(n));
        },
    };
}
