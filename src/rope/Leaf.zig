const std = @import("std");
const Allocator = std.mem.Allocator;

const LeafSize = @import("index.zig").LeafSize;

const Leaf = @This();

// Implemented as a ring buffer. Capacity is always leaf_size
buffer: [*]u8,
start: LeafSize,

pub fn insert(leaf: *Leaf, capacity: LeafSize, weight: LeafSize, text: []const u8, index: usize) !void {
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

test insert {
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

            var leaf = Leaf{
                .buffer = &buffer,
                .start = start,
            };

            try leaf.insert(64, @truncate(initial_text.len), "world", index);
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

pub fn remove(leaf: *Leaf, capacity: LeafSize, weight: LeafSize, index: LeafSize, n: LeafSize) !void {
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

test remove {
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

            var leaf = Leaf{
                .buffer = &buffer,
                .start = start,
            };

            try leaf.remove(64, @truncate(initial_text.len), index, n);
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

pub fn print(
    leaf: Leaf, allocator: Allocator, capacity: LeafSize, weight: LeafSize, text_array: *std.ArrayListUnmanaged(u8),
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
    leaf: Leaf, allocator: Allocator, capacity: LeafSize, weight: LeafSize, text_array: *std.ArrayListUnmanaged(u8),
    index: LeafSize, n: LeafSize,
) !void {
    var i = @min(index, weight);
    while (i < index + @min(n, weight)) : (i += 1) {
        try text_array.append(allocator, leaf.buffer[(leaf.start + i) % capacity]);
    }
}
