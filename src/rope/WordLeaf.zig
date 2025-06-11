const std = @import("std");
const Allocator = std.mem.Allocator;

const Leaf = @This();

buffer: []u8,

pub fn insert(leaf: *Leaf, allocator: Allocator, text: []const u8, index: usize) !void {
    std.debug.assert(index <= leaf.buffer.len);

    if (allocator.remap(leaf.buffer, leaf.buffer.len + text.len)) |buffer| {
        leaf.buffer = buffer;
    } else {
        const old_buffer = leaf.buffer;
        defer allocator.free(old_buffer);

        leaf.buffer = try allocator.alloc(u8, leaf.buffer.len + text.len);
        @memcpy(leaf.buffer.ptr, old_buffer);
    }

    var i = leaf.buffer.len;
    while (i > index) : (i -= 1) {
        leaf.buffer[i - 1 + text.len] = leaf.buffer[i - 1];
    }

    var j: usize = 0;
    while (j < text.len) : (j += 1) {
        leaf.buffer[index + j] = text[j];
    }
}

test insert {
    const allocator = std.testing.allocator;

    const Test = struct{
        pub fn testLeafInsert(
            comptime initial_text: []const u8, index: usize,
            expected_text: []const u8,
        ) !void {
            var buffer = [_]u8{0} ** initial_text.len;
            var i: usize = 0;
            while (i < initial_text.len) : (i += 1) {
                buffer[i] = initial_text[i];
            }

            var leaf = Leaf{ .buffer = &buffer };
            try leaf.insert(allocator, "world", index);

            var text_array = std.ArrayListUnmanaged(u8).empty;
            defer text_array.deinit(allocator);
            try leaf.print(allocator, &text_array);
            try std.testing.expectEqualStrings(expected_text, text_array.items);
        }
    };

    try Test.testLeafInsert("hello", 0, "worldhello");
    try Test.testLeafInsert("hello", 1, "hworldello");
    try Test.testLeafInsert("hello", 5, "helloworld");
    try Test.testLeafInsert("hello", 1, "hworldello");
    try Test.testLeafInsert("zz", 1, "zworldz");
    try Test.testLeafInsert("abcdabcdabcdabcdabcdabcdabcdabcda", 0, "worldabcdabcdabcdabcdabcdabcdabcdabcda");
}

pub fn remove(leaf: *Leaf, allocator: Allocator, index: usize, n: usize) !void {
    var i = index;
    while (i + n < leaf.buffer.len) : (i += 1) {
        leaf.buffer[i] = leaf.buffer[i + n];
    }
    leaf.buffer = allocator.remap(leaf.buffer, leaf.buffer.len -| n).?;
}

test remove {
    const allocator = std.testing.allocator;

    const Test = struct{
        pub fn testLeafRemove(
            comptime initial_text: []const u8, index: usize, n: usize,
            expected_text: []const u8,
        ) !void {
            var buffer = [_]u8{0} ** initial_text.len;
            var i: usize = 0;
            while (i < initial_text.len) : (i += 1) {
                buffer[i] = initial_text[i];
            }

            var leaf = Leaf{ .buffer = &buffer };
            try leaf.remove(allocator, index, n);

            var text_array = std.ArrayListUnmanaged(u8).empty;
            defer text_array.deinit(allocator);
            try leaf.print(allocator, &text_array);
            try std.testing.expectEqualStrings(expected_text, text_array.items);
        }
    };

    try Test.testLeafRemove("hello", 0, 0, "hello");
    try Test.testLeafRemove("hello", 0, 1, "ello");
    try Test.testLeafRemove("hello", 0, 5, "");

    try Test.testLeafRemove("hello", 1, 0, "hello");
    try Test.testLeafRemove("hello", 1, 1, "hllo");
    try Test.testLeafRemove("hello", 1, 5, "h");

    try Test.testLeafRemove("hello", 5, 0, "hello");
    try Test.testLeafRemove("hello", 5, 1, "hello");

    try Test.testLeafRemove("hello", 0, 0, "hello");
    try Test.testLeafRemove("hello", 0, 1, "ello");
    try Test.testLeafRemove("hello", 0, 2, "llo");
    try Test.testLeafRemove("hello", 0, 5, "");
}

pub fn print(
    leaf: Leaf, allocator: Allocator, text_array: *std.ArrayListUnmanaged(u8),
) !void {
    try text_array.appendSlice(allocator, leaf.buffer);
}

pub fn printRange(
    leaf: Leaf, allocator: Allocator, text_array: *std.ArrayListUnmanaged(u8),
    index: usize, n: usize,
) !void {
    try text_array.appendSlice(allocator, leaf.buffer[index..index + n]);
}
