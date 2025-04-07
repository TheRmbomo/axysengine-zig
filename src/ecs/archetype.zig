const std = @import("std");

const EntityID = @import("world.zig").EntityID;
const IComponentList = @import("componentList.zig").IComponentList;
const ComponentList = @import("componentList.zig").ComponentList;

const Allocator = std.mem.Allocator;
const hashString = std.hash_map.hashString;

const ArchetypeKeyHasher = struct{
    pub fn hash(_: @This(), key: ArchetypeKey) u32 {
        return @truncate(hashString(key.name) ^ hashString(key.type_name));
    }

    pub fn eql(_: @This(), a: ArchetypeKey, b: ArchetypeKey, _: usize) bool {
        return std.meta.eql(a, b);
    }
};

pub const ArchetypeKey = struct{
    name: []const u8,
    type_name: []const u8,

    pub fn format(
        self: @This(),
        comptime _: []const u8,
        _: std.fmt.FormatOptions,
        writer: anytype,
    ) !void {
        _ = try writer.print("Key<\"{s}:{s}\">", .{self.name, self.type_name});
    }
};

pub const Archetype = struct {
    hash: u64,
    component_lists: std.ArrayHashMapUnmanaged(ArchetypeKey, IComponentList, ArchetypeKeyHasher, true) = .empty,
    entity_ids: std.ArrayListUnmanaged(EntityID) = .empty,

    pub fn new(self: *Archetype, allocator: Allocator, entity: EntityID) error{OutOfMemory}!u32 {
        const new_row = self.entity_ids.items.len;
        try self.entity_ids.append(allocator, entity);
        return @as(u32, @intCast(new_row));
    }

    pub fn undoNew(self: *Archetype) void {
        _ = self.entity_ids.pop();
    }

    pub fn contains(self: Archetype, comptime Component: type, name: []const u8) bool {
        return self.component_lists.contains(.{
            .name = name,
            .type_name = @typeName(Component),
        });
    }

    pub fn get(
        self: Archetype, comptime Component: type, name: []const u8
    ) ?*ComponentList(Component) {
        if (self.component_lists.get(.{
            .name = name,
            .type_name = @typeName(Component),
        })) |list| {
            return IComponentList.cast(list.ptr, Component);
        }
        return null;
    }

    pub fn set(self: *Archetype, row_index: u32, name: []const u8, component: anytype) !void {
        const Component = @TypeOf(component);
        const component_list_interface = self.component_lists.get(.{
            .name = name,
            .type_name = @typeName(Component),
        }).?;
        var component_list = IComponentList.cast(component_list_interface.ptr, Component);
        try component_list.set(row_index, component);
    }

    pub fn putColumn(
        self: *Archetype, allocator: std.mem.Allocator,
        comptime Component: type, name: []const u8, component: anytype
    ) !void {
        try self.component_lists.put(allocator, .{
            .name = name,
            .type_name = @typeName(Component),
        }, component);
    }

    pub fn removeColumn(
        self: *Archetype, comptime Component: type, name: []const u8
    ) bool {
        return self.component_lists.swapRemove(.{
            .name = name,
            .type_name = @typeName(Component)
        });
    }

    pub fn removeRow(self: *Archetype, row_index: u32) void {
        std.debug.assert(self.entity_ids.items.len > row_index);
        for (self.component_lists.values()) |list| list.remove(list.ptr, row_index);
        _ = self.entity_ids.swapRemove(row_index);
    }

    pub fn copyColumnsExcept(
        self: *Archetype, allocator: Allocator,
        src_archetype: *const Archetype,
        comptime ExceptColumnType: type, except_column_name: []const u8
    ) !void {
        var column_iter = src_archetype.component_lists.iterator();
        while (column_iter.next()) |col_entry| {
            const column_key = col_entry.key_ptr.*;
            if (std.meta.eql(column_key, .{
                .name = except_column_name,
                .type_name = @typeName(ExceptColumnType),
            }))
            continue;

            var list: IComponentList = undefined;
            try col_entry.value_ptr.cloneType(col_entry.value_ptr, allocator, &list);
            try self.component_lists.put(allocator, col_entry.key_ptr.*, list);
        }
    }

    pub fn copyRowsExcept(
        self: *Archetype,
        src_archetype: *const Archetype, new_row: u32, old_row: u32,
        comptime ExceptColumnType: type, except_column_name: []const u8
    ) !void {
        var column_iter = src_archetype.component_lists.iterator();
        while (column_iter.next()) |col_entry| {
            const column_key = col_entry.key_ptr.*;
            if (std.meta.eql(column_key, .{
                .name = except_column_name,
                .type_name = @typeName(ExceptColumnType),
            }))
            continue;

            const old_component_list = col_entry.value_ptr;
            var new_component_list = self.component_lists.get(column_key).?;
            new_component_list.copy(
                &new_component_list, new_row, old_component_list, old_row
            ) catch |err| {
                self.undoNew();
                return err;
            };
        }
    }

    const Action = enum{
        set,
        remove,
    };

    pub fn newHash(
        self: *const Archetype, action: Action,
        comptime Component: type, name: []const u8
    ) u64 {
        // const component_name = name ++ "_" ++ @typeName(Component);
        const key = ArchetypeKey{
            .name = name,
            .type_name = @typeName(Component),
        };
        const have_already = self.component_lists.contains(key);
        return switch (action) {
            .set =>
                if (have_already) self.hash
                else self.hash ^ (&ArchetypeKeyHasher{}).hash(key),
                    .remove =>
                        if (!have_already) self.hash
                        else self.hash ^ (&ArchetypeKeyHasher{}).hash(key),
                    };
    }

    pub fn calculateHash(self: *Archetype) void {
        self.hash = 0;
        var iter = self.component_lists.iterator();
        while (iter.next()) |entry| {
            const key = entry.key_ptr.*;
            self.hash ^= (&ArchetypeKeyHasher{}).hash(key);
        }
    }

    pub fn deinit(self: *Archetype, allocator: Allocator) void {
        for (self.component_lists.values()) |componentList| {
            componentList.deinit(allocator, componentList.ptr);
        }
        self.entity_ids.deinit(allocator);
        self.component_lists.deinit(allocator);
    }
};
