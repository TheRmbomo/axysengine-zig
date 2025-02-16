const std = @import("std");

const EntityID = @import("world.zig").EntityID;
const IComponentList = @import("componentList.zig").IComponentList;
const ComponentList = @import("componentList.zig").ComponentList;

const Allocator = std.mem.Allocator;

pub const Archetype = struct {
	hash: u64,
	componentLists: std.StringArrayHashMapUnmanaged(IComponentList) = .{},
	entity_ids: std.ArrayListUnmanaged(EntityID) = .{},

	pub fn new(self: *Archetype, allocator: Allocator, entity: EntityID) !u32 {
		const new_row_index = self.entity_ids.items.len;
		try self.entity_ids.append(allocator, entity);
		const casted_new_row_index: u32 = @intCast(new_row_index);
		return casted_new_row_index;
	}

	pub fn undoNew(self: *Archetype) void {
		_ = self.entity_ids.pop();
	}

	pub fn contains(self: Archetype, comptime Component: type, comptime name: []const u8) bool {
		return self.componentLists.contains(name ++ "_" ++ @typeName(Component));
	}

	pub fn get(
		self: Archetype, comptime Component: type, comptime name: []const u8
	) ?*ComponentList(Component) {
		if (self.componentLists.get(name ++ "_" ++ @typeName(Component))) |list| {
			return IComponentList.cast(list.ptr, Component);
		}
		return null;
	}

	pub fn set(self: *Archetype, row_index: u32, comptime name: []const u8, component: anytype) !void {
		const Component = @TypeOf(component);
		const component_list_interface = self.componentLists.get(name ++ "_" ++ @typeName(Component)).?;
		var component_list = IComponentList.cast(component_list_interface.ptr, Component);
		try component_list.set(row_index, component);
	}

	pub fn putColumn(
		self: *Archetype, allocator: std.mem.Allocator,
		comptime Component: type, comptime name: []const u8, component: anytype
	) !void {
		try self.componentLists.put(allocator, name ++ "_" ++ @typeName(Component), component);
	}

	pub fn removeColumn(
		self: *Archetype, comptime Component: type, comptime name: []const u8
	) bool {
		return self.componentLists.swapRemove(name ++ "_" ++ @typeName(Component));
	}

	pub fn removeRow(self: *Archetype, row_index: u32) void {
		std.debug.assert(self.entity_ids.items.len > 0);
		_ = self.entity_ids.swapRemove(row_index);
		for (self.componentLists.values()) |list| list.remove(list.ptr, row_index);
	}

	pub fn copyColumnsExcept(
		self: *Archetype, allocator: Allocator,
		src_archetype: *const Archetype,
		comptime ExceptColumnType: type, comptime except_column_name: []const u8
	) !void {
		var column_iter = src_archetype.componentLists.iterator();
		while (column_iter.next()) |col_entry| {
			const column_name = col_entry.key_ptr.*;
			if (std.mem.eql(u8, column_name, except_column_name ++ "_" ++ @typeName(ExceptColumnType)))
				continue;
			var list: IComponentList = undefined;
			try col_entry.value_ptr.cloneType(
				col_entry.value_ptr, allocator, &list,
				// &self.entity_ids.items.len
			);
			try self.componentLists.put(allocator, col_entry.key_ptr.*, list);
		}
	}

	pub fn copyRowsExcept(
		self: *Archetype,
		src_archetype: *const Archetype, new_row: u32, old_row: u32,
		comptime ExceptColumnType: type, comptime except_column_name: []const u8
	) !void {
		var column_iter = src_archetype.componentLists.iterator();
		while (column_iter.next()) |col_entry| {
			const column_name = col_entry.key_ptr.*;
			if (std.mem.eql(u8, column_name, except_column_name ++ "_" ++ @typeName(ExceptColumnType)))
				continue;

			const old_component_list = col_entry.value_ptr;
			var new_component_list = self.componentLists.get(column_name).?;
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
		comptime Component: type, comptime name: []const u8
	) u64 {
		const component_name = name ++ "_" ++ @typeName(Component);
		const have_already = self.componentLists.contains(component_name);
		return switch (action) {
			.set =>
				if (have_already) self.hash
				else self.hash ^ std.hash_map.hashString(component_name),
			.remove =>
				if (!have_already) self.hash
				else self.hash ^ std.hash_map.hashString(component_name),
		};
	}

	pub fn calculateHash(self: *Archetype) void {
		self.hash = 0;
		var iter = self.componentLists.iterator();
		while (iter.next()) |entry| {
			const component_name = entry.key_ptr.*;
			self.hash ^= std.hash_map.hashString(component_name);
		}
	}

	pub fn deinit(self: *Archetype, allocator: Allocator) void {
		for (self.componentLists.values()) |componentList| {
			componentList.deinit(allocator, componentList.ptr);
		}
		self.entity_ids.deinit(allocator);
		self.componentLists.deinit(allocator);
	}
};
