const std = @import("std");

const Allocator = std.mem.Allocator;

pub const IComponentList = struct {
    ptr: *anyopaque,

    deinit: *const fn (allocator: Allocator, any: *anyopaque) void,
    cloneType: *const fn (
        self: *const IComponentList, allocator: Allocator, dst: *IComponentList,
        // total_entities: *usize,
    ) error{OutOfMemory}!void,
    copy: *const fn (
        self: *IComponentList, dst_row: u32, src: *const IComponentList, src_row: u32,
    ) error{OutOfMemory}!void,
    remove: *const fn (erased: *anyopaque, row: u32) void,

    pub fn init(
        init_allocator: Allocator,
        // total_rows: *usize,
        comptime Component: type
    ) !IComponentList {
        const component_list = try init_allocator.create(ComponentList(Component));
        component_list.* = ComponentList(Component){
            // .total_rows = total_rows,
            .data = std.ArrayList(Component).init(init_allocator),
        };

        return IComponentList{
            .ptr = component_list,
            .cloneType = struct {
                pub fn cloneType(
                    self: *const IComponentList,
                    allocator: Allocator,
                    dst: *IComponentList,
                    // _total_rows: *usize,
                ) !void {
                    const new_component_list = try allocator.create(ComponentList(Component));
                    new_component_list.* = ComponentList(Component){
                        // .total_rows = _total_rows,
                        .data = std.ArrayList(Component).init(allocator),
                    };
                    var tmp = self.*;
                    tmp.ptr = new_component_list;
                    dst.* = tmp;
                }
            }.cloneType,
            .copy = struct {
                pub fn copy(
                    self: *IComponentList, dst_row: u32, src: *const IComponentList, src_row: u32,
                ) !void {
                    var dst = IComponentList.cast(self.ptr, Component);
                    const casted_src = IComponentList.cast(src.ptr, Component);
                    return dst.copy(dst_row, casted_src, src_row);
                }
            }.copy,
            .remove = struct {
                pub fn remove(erased: *anyopaque, row: u32) void {
                    var ptr = IComponentList.cast(erased, Component);
                    ptr.remove(row);
                }
            }.remove,
            .deinit = struct {
                pub fn deinit(allocator: Allocator, any: *anyopaque) void {
                    var ptr = IComponentList.cast(any, Component);
                    ptr.deinit();
                    allocator.destroy(ptr);
                }
            }.deinit,
        };
    }

    pub fn cast(ptr: *anyopaque, comptime Component: type) *ComponentList(Component) {
        const aligned: *ComponentList(Component) = @ptrCast(@alignCast(ptr));
        return aligned;
    }
};

pub fn ComponentList(comptime Component: type) type {
    return struct {
        const Self = @This();
        // total_rows: *usize,
        data: std.ArrayList(Component),

        pub fn remove(self: *Self, row_index: u32) void {
            if (self.data.items.len > row_index) {
                _ = self.data.swapRemove(row_index);
            }
        }

        pub inline fn get(self: Self, row_index: u32) *Component {
            if (row_index >= self.data.items.len) {
                @panic("ComponentList(" ++ @typeName(Component) ++ ").get: Out of bounds: ");
            }
            return &self.data.items[row_index];
        }

        pub inline fn getSlice(self: Self, row_index: u32) []u8 {
            if (row_index >= self.data.items.len) {
                @panic("ComponentList(" ++ @typeName(Component) ++ ").get: Out of bounds: ");
            }
            return &self.data.items[row_index];
        }

        pub fn set(self: *Self, row_index: u32, component: Component) !void {
            if (self.data.items.len <= row_index)
                try self.data.appendNTimes(undefined, self.data.items.len + 1 - row_index);
            self.data.items[row_index] = component;
        }

        pub inline fn copy(dst: *Self, dst_row: u32, src: *const Self, src_row: u32) !void {
            try dst.set(dst_row, src.get(src_row).*);
        }

        pub fn deinit(self: *Self) void {
            self.data.deinit();
        }
    };
}
