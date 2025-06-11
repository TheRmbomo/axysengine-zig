const std = @import("std");

const Node = @import("Node.zig");

pub const Id = u64;
pub const LeafSize = u8;

pub const InternalNode = struct {
    left: Id,
    right: Id,
};
