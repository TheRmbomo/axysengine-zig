const std = @import("std");

const Allocator = std.mem.Allocator;

// Binary tree for efficient mutable text storage for text editors

const LeafSize = u8;

leaf_size: LeafSize = 64,
counter: Id,
root: Id,
nodes: Nodes,
len: usize,

const Rope = @This();
const Id = u64;
pub const Nodes = std.AutoHashMapUnmanaged(Id, Node);

const InternalNode = struct {
    left: Id,
    right: Id,
};

// Implemented as a ring buffer. Capacity is always leaf_size
const LeafNode = struct {
    buffer: [*]u8,
    start: LeafSize,

    pub fn insert(leaf: *LeafNode, capacity: LeafSize, weight: LeafSize, text: []const u8, index: usize) !void {
        if (weight + text.len > capacity)
            return error.Overflow;

        if (index > weight)
            return error.Overflow;

        var i = weight;
        while (i > index) : (i -= 1) {
            const from = (leaf.start + i - 1) % capacity;
            const to = (leaf.start + i - 1 + text.len) % capacity;
            leaf.buffer[to] = leaf.buffer[from];
        }

        var j: LeafSize = 0;
        while (j < text.len) : (j += 1) {
            leaf.buffer[(leaf.start + index + j) % capacity] = text[j];
        }
    }

    pub fn remove(leaf: *LeafNode, capacity: LeafSize, weight: LeafSize, index: LeafSize, n: LeafSize) !void {
        if (index == 0) {
            leaf.start = (leaf.start + @min(n, weight)) % capacity;
        } else if (index + n >= weight) {
            // Just adjust weight
            return;
        } else if (index < weight) {
            var i = index;
            while (i < weight) : (i += 1) {
                const from = (leaf.start + i + n) % capacity;
                const to = (leaf.start + i) % capacity;
                leaf.buffer[to] = leaf.buffer[from];
            }
        }
    }

    pub fn print(
        leaf: LeafNode, allocator: Allocator, capacity: LeafSize, weight: LeafSize, text_array: *std.ArrayListUnmanaged(u8),
    ) !void {
        const end = leaf.start + weight;
        if (end > capacity) {
            try text_array.appendSlice(allocator, leaf.buffer[leaf.start..capacity]);
            try text_array.appendSlice(allocator, leaf.buffer[0..end % capacity]);
        } else {
            try text_array.appendSlice(allocator, leaf.buffer[leaf.start..end]);
        }
    }

    pub fn printRange(
        leaf: LeafNode, allocator: Allocator, capacity: LeafSize, weight: LeafSize, text_array: *std.ArrayListUnmanaged(u8),
        index: LeafSize, n: LeafSize,
    ) !void {
        var i = @min(index, weight);
        while (i < index + @min(n, weight)) : (i += 1) {
            try text_array.append(allocator, leaf.buffer[(leaf.start + i) % capacity]);
        }
    }
};

test "LeafNode.insert" {
    const allocator = std.testing.allocator;

    const Test = struct{
        pub fn testLeafInsert(
            start: LeafSize, initial_text: []const u8, index: LeafSize,
            expected_text: []const u8,
        ) !void {
            var buffer = [_]u8{0} ** 64;

            var i: usize = 0;
            while (i < initial_text.len) : (i += 1) {
                buffer[(start + i) % 64] = initial_text[i];
            }

            var text_array = std.ArrayListUnmanaged(u8).empty;
            defer text_array.deinit(allocator);

            var leaf = LeafNode{
                .buffer = &buffer,
                .start = start,
            };

            try leaf.insert(64, @truncate(initial_text.len), "world", index);
            text_array.clearAndFree(allocator);
            try leaf.print(allocator, 64, @truncate(initial_text.len + 5), &text_array);
            try std.testing.expectEqualStrings(expected_text, text_array.items);
        }
    };

    try Test.testLeafInsert(0, "hello", 0, "worldhello");
    try Test.testLeafInsert(0, "hello", 1, "hworldello");
    try Test.testLeafInsert(0, "hello", 5, "helloworld");
    try Test.testLeafInsert(63, "hello", 1, "hworldello");
    try Test.testLeafInsert(0, "zz", 1, "zworldz");
    try Test.testLeafInsert(0, "abcdabcdabcdabcdabcdabcdabcdabcda", 0, "worldabcdabcdabcdabcdabcdabcdabcdabcda");
}

test "LeafNode.remove" {
    const allocator = std.testing.allocator;

    const Test = struct{
        pub fn testLeafRemove(
            start: LeafSize, initial_text: []const u8, index: LeafSize, n: LeafSize,
            expected_text: []const u8,
        ) !void {
            var buffer = [_]u8{0} ** 64;

            var i: usize = 0;
            while (i < initial_text.len) : (i += 1) {
                buffer[(start + i) % 64] = initial_text[i];
            }

            var text_array = std.ArrayListUnmanaged(u8).empty;
            defer text_array.deinit(allocator);

            var leaf = LeafNode{
                .buffer = &buffer,
                .start = start,
            };

            try leaf.remove(64, @truncate(initial_text.len), index, n);
            text_array.clearAndFree(allocator);
            try leaf.print(allocator, 64, @truncate(initial_text.len - @min(initial_text.len - index, n)), &text_array);
            try std.testing.expectEqualStrings(expected_text, text_array.items);
        }
    };

    try Test.testLeafRemove(0, "hello", 0, 0, "hello");
    try Test.testLeafRemove(0, "hello", 0, 1, "ello");
    try Test.testLeafRemove(0, "hello", 0, 5, "");

    try Test.testLeafRemove(0, "hello", 1, 0, "hello");
    try Test.testLeafRemove(0, "hello", 1, 1, "hllo");
    try Test.testLeafRemove(0, "hello", 1, 5, "h");

    try Test.testLeafRemove(0, "hello", 5, 0, "hello");
    try Test.testLeafRemove(0, "hello", 5, 1, "hello");

    try Test.testLeafRemove(63, "hello", 0, 0, "hello");
    try Test.testLeafRemove(63, "hello", 0, 1, "ello");
    try Test.testLeafRemove(63, "hello", 0, 2, "llo");
    try Test.testLeafRemove(63, "hello", 0, 5, "");
}

pub const Node = struct {
    weight: usize,
    data: union(enum) {
        internal: InternalNode,
        leaf: LeafNode,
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
};

pub fn init(allocator: Allocator, leaf_size: LeafSize, text: []const u8) !Rope {
    var rope = Rope{
        .leaf_size = leaf_size,
        .counter = 0,
        .nodes = .empty,
        .root = undefined,
        .len = undefined,
    };
    rope.root = try rope.build(allocator, text);
    rope.len = Node.len(rope.nodes, rope.root);

    return rope;
}

test init {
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

pub fn deinit(rope: *Rope, allocator: Allocator) void {
    var iter = rope.nodes.iterator();
    while (iter.next()) |entry| {
        const node = entry.value_ptr;
        switch (node.data) {
            .leaf => |leaf| allocator.free(leaf.buffer[0..rope.leaf_size]),
            .internal => {},
        }
    }
    rope.nodes.deinit(allocator);
}

fn newId(rope: *Rope) @TypeOf(rope.counter) {
    defer rope.counter += 1;
    return rope.counter;
}

// Duplicates the supplied data
fn newLeaf(rope: *Rope, allocator: Allocator, text: []const u8) !Id {
    if (text.len > rope.leaf_size)
        return error.TextTooLong;

    const buffer: [*]u8 = @ptrCast(try allocator.alloc(u8, rope.leaf_size));
    @memcpy(buffer, text);

    const id = rope.newId();
    try rope.nodes.put(allocator, id, .{
        .weight = text.len,
        .data = .{ .leaf = .{
            .buffer = buffer,
            .start = 0,
        } },
    });
    return id;
}

fn concat(rope: *Rope, allocator: Allocator, left: Id, right: Id) !Id {
    const id = rope.newId();
    try rope.nodes.put(allocator, id, .{
        .weight = Node.len(rope.nodes, left),
        .data = .{ .internal = .{
            .left = left,
            .right = right,
        } },
    });
    return id;
}

fn build(rope: *Rope, allocator: Allocator, text_chunk: []const u8) !Id {
    if (text_chunk.len <= rope.leaf_size) {
        return rope.newLeaf(allocator, text_chunk);
    } else {
        const half = @divFloor(text_chunk.len + 1, 2);
        const left_text = text_chunk[0..half];
        const right_text = text_chunk[half..text_chunk.len];

        return rope.concat(allocator, try rope.build(allocator, left_text), try rope.build(allocator, right_text));
    }
}

const SplitResult = union(enum) {
    prefix, suffix,
    split: Split,
};

const Split = struct {
    left: Id,
    right: Id,
};

// Does not free the node of the supplied id.
fn split(rope: *Rope, allocator: Allocator, id: Id, index: usize) !SplitResult {
    const node = rope.nodes.get(id) orelse return error.MissingId;

    switch (node.data) {
        .internal => |node_internal| {
            if (index < node.weight) {
                const left_split = try rope.split(allocator, node_internal.left, index);

                return switch (left_split) {
                    .split => |split_result| .{ .split = .{
                        .left = split_result.left,
                        .right = try rope.concat(allocator, split_result.right, node_internal.right),
                    } },
                    else => .{ .split = .{
                        .left = node_internal.left,
                        .right = node_internal.right,
                    } },
                };
            } else {
                const right_split = try rope.split(allocator, node_internal.right, index - node.weight);

                return switch (right_split) {
                    .split => |split_result| .{ .split = .{
                        .left = try rope.concat(allocator, node_internal.left, split_result.left),
                        .right = split_result.right,
                    } },
                    else => .{ .split = .{
                        .left = node_internal.left,
                        .right = node_internal.right,
                    } },
                };
            }
        },
        .leaf => |leaf| {
            if (index == 0) return .prefix;
            if (index >= node.weight) return .suffix;

            const left_end = leaf.start + index;
            const right_end = left_end + (node.weight - index);

            const left_text = leaf.buffer[leaf.start..left_end % (rope.leaf_size + 1)];
            const right_text = leaf.buffer[left_end % rope.leaf_size..right_end % (rope.leaf_size + 1)];

            return .{ .split = .{
                .left = try rope.build(allocator, left_text),
                .right = try rope.build(allocator, right_text),
            } };
        },
    }
}

test split {
    const allocator = std.testing.allocator;
    const test_text = "abcd" ** 16 ++ "z";

    const Test = struct{
        fn testRopeSplit(
            text: []const u8, index: usize,
            expected_count: std.AutoHashMapUnmanaged(Id, Node).Size,
        ) !void {
            var rope = try Rope.init(allocator, 64, text);
            defer rope.deinit(allocator);

            _ = try rope.split(allocator, rope.root, index);
            try std.testing.expectEqual(expected_count, rope.nodes.count());
        }
    };

    try Test.testRopeSplit(test_text, 0, 3);
    try Test.testRopeSplit(test_text, 64, 6);
    try Test.testRopeSplit(test_text, 65, 3);
    try Test.testRopeSplit(test_text, 1, 6);
}

pub fn insert(rope: *Rope, allocator: Allocator, text: []const u8, index: usize) !void {
    rope.root = try rope.insertOnNode(allocator, text, rope.root, index);
    rope.len += text.len;
}

test insert {
    const allocator = std.testing.allocator;
    const test_text = "abcd" ** 16 ++ "z";

    const Test = struct{
        fn testRopeInsert(
            text: []const u8, insert_text: []const u8, index: usize,
            expected_count: std.AutoHashMapUnmanaged(Id, Node).Size,
            expected_text: []const u8,
        ) !void {
            var rope = try Rope.init(allocator, 64, text);
            defer rope.deinit(allocator);

            try rope.insert(allocator, insert_text, index);
            std.testing.expectEqual(expected_count, rope.nodes.count()) catch |err| {
                rope.printAllNodes(allocator);
                return err;
            };

            const printed_text = try rope.print(allocator, rope.root);
            defer allocator.free(printed_text);
            std.testing.expectEqualStrings(expected_text, printed_text) catch |err| {
                rope.printAllNodes(allocator);
                return err;
            };
        }
    };

    try Test.testRopeInsert(test_text, "hello ", 0, 3, "hello " ++ test_text);
    try Test.testRopeInsert(test_text, " hello", 65, 3, test_text ++ " hello");
    try Test.testRopeInsert(test_text, " hello ", 1, 3, "a hello bcd" ++ ("abcd" ** 15) ++ "z");
    try Test.testRopeInsert(test_text ** 2, " hello ", 1, 7, "a hello bcd" ++ ("abcd" ** 15) ++ "z" ++ test_text);
    try Test.testRopeInsert(test_text, " hello " ** 16, 1, 10, "a" ++ (" hello " ** 16) ++ "bcd" ++ ("abcd" ** 15) ++ "z");
    try Test.testRopeInsert(test_text ++ "z", " hello ", 65, 3, test_text ++ " hello z");

    {
        var rope = try Rope.init(allocator, 64, "");
        defer rope.deinit(allocator);

        for (0..10000) |i| rope.insert(allocator, "a", rope.len) catch |err| {
            std.debug.print("i {d}\n", .{i});
            return err;
        };
    }
}

fn insertOnNode(rope: *Rope, allocator: Allocator, text: []const u8, id: Id, index: usize) !Id {
    const node = rope.nodes.get(id) orelse return error.MissingId;

    switch (node.data) {
        .internal => |internal| {
            if (index < node.weight) {
                const new_left = try rope.insertOnNode(allocator, text, internal.left, index);
                var node_ptr = rope.nodes.getPtr(id) orelse return error.MissingId;
                node_ptr.data.internal.left = new_left;
                node_ptr.weight = Node.len(rope.nodes, new_left);

                return rope.rebalance(id);
            } else {
                const new_right = try rope.insertOnNode(allocator, text, internal.right, index - node.weight);
                const node_ptr = rope.nodes.getPtr(id) orelse return error.MissingId;
                node_ptr.data.internal.right = new_right;

                return rope.rebalance(id);
            }
        },
        .leaf => {
            if (node.weight + text.len > rope.leaf_size) {
                switch (try rope.split(allocator, id, index)) {
                    .prefix => {
                        const inserted_node = try rope.build(allocator, text);
                        return rope.concat(allocator, inserted_node, id);
                    },
                    .suffix => {
                        const inserted_node = try rope.build(allocator, text);
                        return rope.concat(allocator, id, inserted_node);
                    },
                    .split => |split_result| {
                        if (index <= @divFloor(node.weight, 2)) {
                            const new_left = try rope.insertOnNode(allocator, text, split_result.left, index);
                            return rope.concat(allocator, new_left, split_result.right);
                        } else {
                            const new_right = try rope.insertOnNode(allocator, text, split_result.right, 0);
                            return rope.concat(allocator, split_result.left, new_right);
                        }
                    },
                }
            } else {
                const node_ptr = rope.nodes.getPtr(id) orelse return error.MissingId;
                var leaf = &node_ptr.data.leaf;

                try leaf.insert(rope.leaf_size, @truncate(node.weight), text, index);
                node_ptr.weight += text.len;

                return id;
            }
        },
    }
}

pub fn remove(rope: *Rope, allocator: Allocator, index: usize, n: usize) !void {
    if (try rope.removeOnNode(allocator, rope.root, index, n)) |root| {
        rope.root = root;
        rope.len -= @min(rope.len, n);
    } else if (rope.nodes.getPtr(rope.root)) |root| {
        switch (root.data) {
            .internal => {
                rope.root = try rope.newLeaf(allocator, "");
                rope.len = 0;
            },
            .leaf => {
                root.weight = 0;
                rope.len = 0;
            },
        }
    } else {
        rope.root = try rope.newLeaf(allocator, "");
        rope.len = 0;
    }
}

test remove {
    const allocator = std.testing.allocator;
    const test_text = "abcd" ** 16 ++ "z";

    const Test = struct{
        fn testRopeRemove(
            text: []const u8, index: usize, n: usize,
            expected_text: []const u8,
        ) !void {
            var rope = try Rope.init(allocator, 64, text);
            defer rope.deinit(allocator);

            try rope.remove(allocator, index, n);

            const printed_text = try rope.print(allocator, rope.root);
            defer allocator.free(printed_text);

            std.testing.expectEqualStrings(expected_text, printed_text) catch |err| {
                rope.printAllNodes(allocator);
                return err;
            };
        }
    };

    try Test.testRopeRemove("a", 0, 1, "");

    const half = @divFloor(test_text.len + 1, 2);
    const half_complement = test_text.len - half;

    const test_indices = [_]usize{0, 1, half - 1, half, test_text.len, test_text.len + 1};
    const test_n = [_]usize{0, 1, 2, half, half_complement, test_text.len - 1, test_text.len};

    for (test_indices) |index| for (test_n) |n| {
        const left: []const u8 = test_text[0..@min(test_text.len, index)];
        const right: []const u8 = test_text[@min(test_text.len, index + n)..];

        const expected_text = try std.fmt.allocPrint(allocator, "{s}{s}", .{left, right});
        defer allocator.free(expected_text);

        Test.testRopeRemove(test_text, index, n, expected_text) catch |err| {
            std.debug.print("left {any} | right {any} | expected {any}\n", .{left, right, expected_text});
            std.debug.print("index {d} | n {d} | index {d} | [\"{s}\", \"{s}\"]\n", .{index, n, index, left, right});
            return err;
        };
    };
}

fn removeOnNode(rope: *Rope, allocator: Allocator, id: Id, index: usize, n: usize) !?Id {
    if (n == 0) return id;

    const node = rope.nodes.get(id) orelse return error.MissingId;

    switch (node.data) {
        .internal => |internal| {
            if (index < node.weight) {
                var maybe_left: ?Id = internal.left;
                var maybe_right: ?Id = internal.right;

                maybe_left = try rope.removeOnNode(allocator, internal.left, index, n);

                if (index + n > node.weight) {
                    maybe_right = try rope.removeOnNode(allocator, internal.right, 0, index + n - node.weight);
                }

                if (maybe_left == null and maybe_right == null) {
                    return null;
                } else if (maybe_right == null) {
                    return maybe_left.?;
                } else if (maybe_left == null) {
                    return maybe_right.?;
                }

                var node_ptr = rope.nodes.getPtr(id) orelse return error.MissingId;
                node_ptr.weight = Node.len(rope.nodes, maybe_left.?);

                node_ptr.data.internal.left = maybe_left.?;
                node_ptr.data.internal.right = maybe_right.?;

                return try rope.rebalance(id);
            } else {
                const maybe_right = try rope.removeOnNode(allocator, internal.right, index - node.weight, n);

                if (maybe_right) |right| {
                    var node_ptr = rope.nodes.getPtr(id) orelse return error.MissingId;
                    node_ptr.data.internal.right = right;
                    return id;
                } else {
                    return internal.left;
                }
            }
        },
        .leaf => {
            if (index == 0 and n >= node.weight) {
                return null;
            }

            var node_ptr = rope.nodes.getPtr(id) orelse return error.MissingId;
            const leaf = &node_ptr.data.leaf;

            const adjusted_n: usize = @min(n, node_ptr.weight - @min(index, node_ptr.weight));
            try leaf.remove(rope.leaf_size, @truncate(node_ptr.weight), @truncate(index), @truncate(adjusted_n));

            node_ptr.weight -= adjusted_n;

            return id;
        },
    }
}

fn rebalance(rope: *Rope, id: Id) !Id {
    const node = rope.nodes.get(id) orelse return error.MissingId;

    switch (node.data) {
        .internal => |internal| {
            const left_length = Node.len(rope.nodes, internal.left);
            const right_length = Node.len(rope.nodes, internal.right);

            if (left_length * 2 < right_length) {
                return rope.rotateLeft(id);
            } else if (right_length * 2 < left_length) {
                return rope.rotateRight(id);
            } else return id;
        },
        .leaf => return id,
    }
}

fn rotateLeft(rope: *Rope, a: Id) !Id {
    const a_node = rope.nodes.getPtr(a) orelse return error.MissingId;
    if (a_node.data != .internal) return a;

    const a_internal = &a_node.data.internal;

    const b = a_internal.right;
    const b_node = rope.nodes.getPtr(b) orelse return error.MissingId;
    if (b_node.data != .internal) return a;

    const b_internal = &b_node.data.internal;

    a_internal.right = b_internal.left;
    b_internal.left = a;

    b_node.weight = Node.len(rope.nodes, b_internal.left);

    return b;
}

fn rotateRight(rope: *Rope, a: Id) !Id {
    const a_node = rope.nodes.getPtr(a) orelse return error.MissingId;
    if (a_node.data != .internal) return a;

    const a_internal = &a_node.data.internal;

    const b = a_internal.left;
    const b_node = rope.nodes.getPtr(b) orelse return error.MissingId;
    if (b_node.data != .internal) return a;

    const b_internal = &b_node.data.internal;
    a_internal.left = b_internal.right;
    b_internal.right = a;

    a_node.weight = Node.len(rope.nodes, a_internal.left);

    return b;
}

pub fn print(rope: *const Rope, allocator: Allocator, id: Id) ![]const u8 {
    var text_array = std.ArrayListUnmanaged(u8).empty;
    defer text_array.deinit(allocator);

    try Node.print(allocator, rope.leaf_size, rope.nodes, &text_array, id);
    return text_array.toOwnedSlice(allocator);
}

test print {
    const allocator = std.testing.allocator;
    const text: []const u8 = "abcd" ** 16 ++ "z";

    var rope = try Rope.init(allocator, 64, text);
    defer rope.deinit(allocator);

    const printed_text = try rope.print(allocator, rope.root);
    defer allocator.free(printed_text);

    try std.testing.expectEqualStrings(text, printed_text);
}

pub fn printZ(rope: *const Rope, allocator: Allocator) ![:0]const u8 {
    var text_array = std.ArrayListUnmanaged(u8).empty;
    defer text_array.deinit(allocator);

    try Node.print(allocator, rope.leaf_size, rope.nodes, &text_array, rope.root);
    return text_array.toOwnedSliceSentinel(allocator, 0);
}

pub fn printRangeZ(rope: *const Rope, allocator: Allocator, index: usize, n: usize) ![:0]const u8 {
    var text_array = std.ArrayListUnmanaged(u8).empty;
    defer text_array.deinit(allocator);

    try Node.printRange(allocator, rope.leaf_size, rope.nodes, &text_array, rope.root, index, n);
    return text_array.toOwnedSliceSentinel(allocator, 0);
}

fn printNodes(rope: *const Rope, allocator: Allocator, id: Id) void {
    const node = rope.nodes.get(id) orelse return;
    switch (node.data) {
        .internal => |internal| {
            std.debug.print("{d} | Internal [{d} | {d}]\n", .{id, internal.left, internal.right});
            rope.printNodes(allocator, internal.left);
            rope.printNodes(allocator, internal.right);
        },
        .leaf => |leaf| {
            var text_array = std.ArrayListUnmanaged(u8).empty;
            defer text_array.deinit(allocator);

            leaf.print(allocator, rope.leaf_size, node.weight, &text_array) catch return;
            std.debug.print("{d} | \"{s}\"\n", .{id, text_array.items});
        },
    }
}

fn printAllNodes(rope: *const Rope, allocator: Allocator) void {
    var iter = rope.nodes.iterator();
    while (iter.next()) |entry| switch (entry.value_ptr.data) {
        .internal => |internal| {
            std.debug.print("{d} | Internal [{d} | {d}]\n", .{entry.key_ptr.*, internal.left, internal.right});
        },
        .leaf => |leaf| {
            var text_array = std.ArrayListUnmanaged(u8).empty;
            defer text_array.deinit(allocator);

            leaf.print(allocator, rope.leaf_size, @truncate(entry.value_ptr.weight), &text_array) catch return;
            std.debug.print("{d} | start {d} | \"{s}\"\n", .{entry.key_ptr.*, leaf.start, text_array.items});
        },
    };
}
