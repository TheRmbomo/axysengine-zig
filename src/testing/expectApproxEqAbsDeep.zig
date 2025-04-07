const std = @import("std");

pub inline fn expectApproxEqAbsDeep(expected: anytype, actual: anytype, tolerance: anytype) !void {
    const T = @TypeOf(expected, actual);
    return expectApproxEqAbsDeepInner(T, expected, actual, tolerance);
}

fn expectApproxEqAbsDeepInner(comptime T: type, expected: T, actual: T, tolerance: anytype) !void {
    switch (@typeInfo(@TypeOf(actual))) {
        .float => if (!std.math.approxEqAbs(T, expected, actual, tolerance)) {
            std.debug.print("actual {}, not within absolute tolerance {} of expected {}\n", .{ actual, tolerance, expected });
            return error.TestExpectedApproxEqAbs;
        },

        .comptime_float => @compileError("Cannot approximately compare two comptime_float values"),
        .array => |array| try expectApproxEqAbsSlices(array.child, &expected, &actual, tolerance),
        else => @compileError("Unable to compare non floating point values"),
    }
}

pub fn approxEqAbs(a: anytype, b: @TypeOf(a), tolerance: anytype) bool {
    const T = @TypeOf(a);
    switch (@typeInfo(T)) {
        .float => return std.math.approxEqAbs(T, a, b, tolerance),
        .comptime_float => @compileError("Cannot approximately compare two comptime_float values"),
        .array => {
            if (a.len != b.len) return false;
            for (a, 0..) |e, i|
                if (!approxEqAbs(e, b[i], tolerance)) return false;
            return true;
        },
        else => @compileError("Unable to compare non floating point values"),
    }
}

fn expectApproxEqAbsSlices(
    comptime T: type, expected: []const T, actual: []const T, tolerance: anytype,
) !void {
    if (expected.ptr == actual.ptr and expected.len == actual.len) {
        return;
    }
    const diff_index: usize = diff_index: {
        const shortest = @min(expected.len, actual.len);
        var index: usize = 0;
        while (index < shortest) : (index += 1) {
            if (!approxEqAbs(actual[index], expected[index], tolerance)) break :diff_index index;
        }
        break :diff_index if (expected.len == actual.len) return else shortest;
    };

    if (!std.testing.backend_can_print) {
        return error.TestExpectedEqual;
    }

    std.debug.print("slices differ. first difference occurs at index {d} (0x{X})\n", .{ diff_index, diff_index });

    const max_lines: usize = 16;
    const max_window_size: usize = if (T == u8) max_lines * 16 else max_lines;

    // Print a maximum of max_window_size items of each input, starting just before the
    // first difference to give a bit of context.
    var window_start: usize = 0;
    if (@max(actual.len, expected.len) > max_window_size) {
        const alignment = if (T == u8) 16 else 2;
        window_start = std.mem.alignBackward(usize, diff_index - @min(diff_index, alignment), alignment);
    }
    const expected_window = expected[window_start..@min(expected.len, window_start + max_window_size)];
    const expected_truncated = window_start + expected_window.len < expected.len;
    const actual_window = actual[window_start..@min(actual.len, window_start + max_window_size)];
    const actual_truncated = window_start + actual_window.len < actual.len;

    const stderr = std.io.getStdErr();
    const ttyconf = std.io.tty.detectConfig(stderr);
    var differ = SliceDifferApproxEqAbs(T, @TypeOf(tolerance)){
        .start_index = window_start,
        .expected = expected_window,
        .actual = actual_window,
        .tolerance = tolerance,
        .ttyconf = ttyconf,
    };

    // Print indexes as hex for slices of u8 since it's more likely to be binary data where
    // that is usually useful.
    const index_fmt = if (T == u8) "0x{X}" else "{}";

    std.debug.print("\n============ expected this output: =============  len: {} (0x{X})\n\n", .{ expected.len, expected.len });
    if (window_start > 0) {
        if (T == u8) {
            std.debug.print("... truncated, start index: " ++ index_fmt ++ " ...\n", .{window_start});
        } else {
            std.debug.print("... truncated ...\n", .{});
        }
    }
    differ.write(stderr.writer()) catch {};
    if (expected_truncated) {
        const end_offset = window_start + expected_window.len;
        const num_missing_items = expected.len - (window_start + expected_window.len);
        if (T == u8) {
            std.debug.print("... truncated, indexes [" ++ index_fmt ++ "..] not shown, remaining bytes: " ++ index_fmt ++ " ...\n", .{ end_offset, num_missing_items });
        } else {
            std.debug.print("... truncated, remaining items: " ++ index_fmt ++ " ...\n", .{num_missing_items});
        }
    }

    // now reverse expected/actual and print again
    differ.expected = actual_window;
    differ.actual = expected_window;
    std.debug.print("\n============= instead found this: ==============  len: {} (0x{X})\n\n", .{ actual.len, actual.len });
    if (window_start > 0) {
        if (T == u8) {
            std.debug.print("... truncated, start index: " ++ index_fmt ++ " ...\n", .{window_start});
        } else {
            std.debug.print("... truncated ...\n", .{});
        }
    }
    differ.write(stderr.writer()) catch {};
    if (actual_truncated) {
        const end_offset = window_start + actual_window.len;
        const num_missing_items = actual.len - (window_start + actual_window.len);
        if (T == u8) {
            std.debug.print("... truncated, indexes [" ++ index_fmt ++ "..] not shown, remaining bytes: " ++ index_fmt ++ " ...\n", .{ end_offset, num_missing_items });
        } else {
            std.debug.print("... truncated, remaining items: " ++ index_fmt ++ " ...\n", .{num_missing_items});
        }
    }
    std.debug.print("\n================================================\n\n", .{});

    return error.TestExpectedEqual;
}

fn SliceDifferApproxEqAbs(comptime T: type, comptime Tolerance: type) type {
    return struct {
        start_index: usize,
        expected: []const T,
        actual: []const T,
        tolerance: Tolerance,
        ttyconf: std.io.tty.Config,

        const Self = @This();

        pub fn write(self: Self, writer: anytype) !void {
            for (self.expected, 0..) |value, i| {
                const full_index = self.start_index + i;
                const diff = if (i < self.actual.len) !approxEqAbs(self.actual[i], value, self.tolerance) else true;
                if (diff) try self.ttyconf.setColor(writer, .red);
                if (@typeInfo(T) == .pointer) {
                    try writer.print("[{}]{*}: {any}\n", .{ full_index, value, value });
                } else {
                    try writer.print("[{}]: {any}\n", .{ full_index, value });
                }
                if (diff) try self.ttyconf.setColor(writer, .reset);
            }
        }
    };
}
