const std = @import("std");
const gl = @import("gl");

// const gestures = @import("gestures.zig");
const Archetype = @import("archetype.zig").Archetype;
const IComponentList = @import("componentList.zig").IComponentList;
const ComponentList = @import("componentList.zig").ComponentList;
const Entity = @import("entity.zig").Entity;

const Allocator = std.mem.Allocator;

pub const EntityID = u64;

// const void_archetype_hash = std.math.maxInt(u64);
const void_archetype_hash = 0;

pub const World = struct {
	allocator: std.mem.Allocator,

	counter: EntityID = 0,
	entities: std.AutoHashMapUnmanaged(EntityID, Pointer) = .{},
	archetypes: std.AutoArrayHashMapUnmanaged(u64, Archetype) = .{},

	pub const Pointer = struct {
		archetype_index: u16,
		row_index: u32,
	};

	pub fn init(allocator: std.mem.Allocator) !World {
		var world = World{
			.allocator = allocator,
		};

		try world.archetypes.put(world.allocator, void_archetype_hash, Archetype{
			.hash = void_archetype_hash,
		});

		return world;
	}

	const FieldType = union(enum) {
		void,
		id,
		pointer: type,
		optional_void,
		optional_ptr: type,
	};

	fn queryFieldType(comptime field: std.builtin.Type.StructField) FieldType {
		const field_type = @typeInfo(field.type);

		return if (field.type == void) .void
		else if (field.type == EntityID) .id
		else if (field_type == .pointer) ptr: {
			const Component = field_type.pointer.child;
			if (Component == void) @compileError(
				"Query field '" ++ field.name ++ "': void cannot be * or ?*"
			) else if (Component == EntityID) @compileError(
				"Query field '" ++ field.name ++ "': EntityID cannot be * or ?*"
			);

			break :ptr .{ .pointer = Component };
		} else if (field_type == .optional and @typeInfo(field_type.optional.child) == .void)
			.optional_void
		else if (field_type == .optional and @typeInfo(field_type.optional.child) == .pointer)
			.{ .optional_ptr = @typeInfo(field_type.optional.child).pointer.child }
		else @compileError(
			"Query field '" ++ field.name ++ "' must be void, EntityID, *, or ?*"
		);
	}

	pub fn query(
		world: *World,
		comptime Query: type,
		comptime exclude: ?type,
	) error{OutOfMemory}!std.ArrayList(Query) {
		comptime std.debug.assert(@typeInfo(Query) == .@"struct");
		const fields = @typeInfo(Query).@"struct".fields;
		comptime std.debug.assert(fields.len > 0);

		var query_list = std.ArrayList(Query).init(world.allocator);

		var iter = world.archetypes.iterator();
		each_archetype: while (iter.next()) |archetype_entry| {
			const archetype: *Archetype = archetype_entry.value_ptr;

			inline for (fields) |field| switch (queryFieldType(field)) {
				.void => if (!archetype.contains(void, field.name)) continue :each_archetype,
				.pointer => |Component| if (!archetype.contains(Component, field.name)) {
					continue :each_archetype;
				},
				else => continue,
			};

			if (exclude) |Exclude| {
				const exclude_fields = std.meta.fields(Exclude);
				var match_exclude = exclude_fields.len > 0;
				inline for (exclude_fields) |field| switch (queryFieldType(field)) {
					.void => if (!archetype.contains(void, field.name)) {
						match_exclude = false;
					},
					.pointer => |Component| if (!archetype.contains(Component, field.name)) {
						match_exclude = false;
					},
					else => continue,
				};
				if (match_exclude) continue :each_archetype;
			}

			for (archetype.entity_ids.items) |entity_id| {
				var item: Query = undefined;
				inline for (fields) |field| switch (queryFieldType(field)) {
					.void => @field(item, field.name) = {},
					.id => @field(item, field.name) = entity_id,
					.pointer => |Component| {
						const component_list = archetype.get(Component, field.name).?;
						const ptr = world.entities.get(entity_id).?;
						@field(item, field.name) = component_list.get(ptr.row_index);
					},
					.optional_void => {
						if (archetype.get(void, field.name)) @field(item, field.name) = {}
						else @field(item, field.name) = null;
					},
					.optional_ptr => |Component| {
						if (archetype.get(Component, field.name)) |component_list| {
							const ptr = world.entities.get(entity_id).?;
							@field(item, field.name) = component_list.get(ptr.row_index);
						} else @field(item, field.name) = null;
					},
				};
				try query_list.append(item);
			}
		}

		return query_list;
	}

	pub fn querySingle(
		world: *World,
		comptime Query: type,
		comptime exclude: ?type,
	) ?Query {
		comptime std.debug.assert(@typeInfo(Query) == .@"struct");
		const fields = @typeInfo(Query).@"struct".fields;
		comptime std.debug.assert(fields.len > 0);

		var iter = world.archetypes.iterator();
		each_archetype: while (iter.next()) |archetype_entry| {
			const archetype = archetype_entry.value_ptr;

			inline for (fields) |field| switch (queryFieldType(field)) {
				.void => if (!archetype.contains(void, field.name)) continue :each_archetype,
				.pointer => |Component| if (!archetype.contains(Component, field.name)) {
					continue :each_archetype;
				},
				else => continue,
			};

			if (exclude) |Exclude| {
				const exclude_fields = std.meta.fields(Exclude);
				var match_exclude = exclude_fields.len > 0;
				inline for (exclude_fields) |field| switch (queryFieldType(field)) {
					.void => if (!archetype.contains(void, field.name)) {
						match_exclude = false;
					},
					.pointer => |Component| if (!archetype.contains(Component, field.name)) {
						match_exclude = false;
					},
					else => continue,
				};
				if (match_exclude) continue :each_archetype;
			}

			for (archetype.entity_ids.items) |entity_id| {
				var item: Query = undefined;
				inline for (fields) |field| switch (queryFieldType(field)) {
					.void => @field(item, field.name) = {},
					.id => @field(item, field.name) = entity_id,
					.pointer => |Component| {
						const component_list = archetype.get(Component, field.name).?;
						const ptr = world.entities.get(entity_id).?;
						@field(item, field.name) = component_list.get(ptr.row_index);
					},
					.optional_void => {
						if (archetype.get(void, field.name)) @field(item, field.name) = {}
						else @field(item, field.name) = null;
					},
					.optional_ptr => |Component| {
						if (archetype.get(Component, field.name)) |component_list| {
							const ptr = world.entities.get(entity_id).?;
							@field(item, field.name) = component_list.get(ptr.row_index);
						} else @field(item, field.name) = null;
					},
				};
				return item;
			}
		}

		return null;
	}

	pub inline fn archetypeByID(world: *const World, entity: EntityID) *Archetype {
		const ptr = world.entities.get(entity).?;
		return &world.archetypes.values()[ptr.archetype_index];
	}

	pub fn getComponent(
		world: *World, entity: EntityID, comptime Component: type, comptime name: []const u8,
	) ?*Component {
		const archetype = world.archetypeByID(entity);
		const component_list = archetype.get(Component, name) orelse return null;
		const ptr = world.entities.get(entity).?;
		return component_list.get(ptr.row_index);
	}

	pub fn matchComponents(
		world: *World, entity: EntityID, Query: type,
	) ?Query {
		const queryType = @typeInfo(Query);
		std.debug.assert(queryType == .@"struct");

		const archetype = world.archetypeByID(entity);
		var item: Query = undefined;
		inline for (queryType.@"struct".fields) |field| {
			const field_Type = @typeInfo(field.type);

			if (field.type == void) {
				@field(item, field.name) = {};
			} else if (field_Type == .pointer) {
				const Component = field_Type.pointer.child;
				if (Component == void) @compileError(
					"Match field '" ++ field.name ++ "': void cannot be * or ?*"
				);

				const component_list = archetype.get(Component, field.name) orelse return null;
				const ptr = world.entities.get(entity).?;
				@field(item, field.name) = component_list.get(ptr.row_index);
			} else if (field_Type == .optional and @typeInfo(field_Type.optional.child) == .void) {
				if (archetype.get(void, field.name) != null) @field(item, field.name) = {}
				else @field(item, field.name) = null;
			} else if (field_Type == .optional and @typeInfo(field_Type.optional.child) == .pointer) {
				const OptionalComponent = @typeInfo(field_Type.optional.child).pointer.child;
				if (OptionalComponent == void) @compileError(
					"Match field '" ++ field.name ++ "': void cannot be * or ?*"
				);

				if (archetype.get(OptionalComponent, field.name)) |component_list| {
					const ptr = world.entities.get(entity).?;
					@field(item, field.name) = component_list.get(ptr.row_index);
				} else @field(item, field.name) = null;
			} else @compileError(
				"Match field '" ++ field.name ++ "' must be void, *, or ?*"
			);
		}
		return item;
	}

	pub fn setComponent(
		world: *World, entity: EntityID, comptime name: []const u8, value: anytype,
	) error{OutOfMemory}!void {
		var old_archetype = world.archetypeByID(entity);

		const Component = @TypeOf(value);

		const old_hash = old_archetype.hash;
		const new_hash = old_archetype.newHash(.set, Component, name);

		const new_archetype_entry = try world.archetypes.getOrPut(world.allocator, new_hash);
		// old_archetype may become invalid after world.archetypes.getOrPut, so redefine it
		old_archetype = world.archetypeByID(entity);
		if (!new_archetype_entry.found_existing) {
			new_archetype_entry.value_ptr.* = Archetype{.hash = 0};
			var new_archetype: *Archetype = new_archetype_entry.value_ptr;
			var old_column_iter = old_archetype.componentLists.iterator();
			while (old_column_iter.next()) |old_column_entry| {
				const column_name = old_column_entry.key_ptr.*;

				var list: IComponentList = undefined;
				old_column_entry.value_ptr.cloneType(
					old_column_entry.value_ptr, world.allocator, &list,
					// &new_archetype.entity_ids.items.len
				) catch |err| {
					std.debug.assert(world.archetypes.swapRemove(new_hash));
					return err;
				};
				new_archetype.componentLists.put(world.allocator, column_name, list) catch |err| {
					std.debug.assert(world.archetypes.swapRemove(new_hash));
					return err;
				};
			}

			const list = IComponentList.init(
				world.allocator,
				// &new_archetype.entity_ids.items.len,
				Component,
			) catch |err| {
				std.debug.assert(world.archetypes.swapRemove(new_hash));
				return err;
			};

			new_archetype.putColumn(world.allocator, Component, name, list) catch |err| {
				std.debug.assert(world.archetypes.swapRemove(new_hash));
				return err;
			};

			new_archetype.calculateHash();
		}

		var new_archetype: *Archetype = new_archetype_entry.value_ptr;
		if (new_hash == old_hash) {
			const ptr = world.entities.get(entity).?;
			try new_archetype.set(ptr.row_index, name, value);
			return;
		}

		const new_row = try new_archetype.new(world.allocator, entity);
		const old_ptr = world.entities.get(entity).?;

		var old_column_iter = old_archetype.componentLists.iterator();
		while (old_column_iter.next()) |old_column_entry| {
			const old_component_list = old_column_entry.value_ptr;
			var new_component_list = new_archetype.componentLists.get(old_column_entry.key_ptr.*).?;
			new_component_list.copy(
				&new_component_list, new_row, old_component_list, old_ptr.row_index,
			) catch |err| {
				new_archetype.undoNew();
				return err;
			};
		}
		new_archetype.entity_ids.items[new_row] = entity;
		new_archetype.set(new_row, name, value) catch |err| {
			new_archetype.undoNew();
			return err;
		};

		const swapped_entity_id = old_archetype.entity_ids.items[old_archetype.entity_ids.items.len - 1];
		old_archetype.removeRow(old_ptr.row_index);

		try world.entities.put(world.allocator, swapped_entity_id, old_ptr);
		try world.entities.put(world.allocator, entity, Pointer{
			.archetype_index = @intCast(new_archetype_entry.index),
			.row_index = new_row,
		});
		return;
	}

	pub fn removeComponent(
		world: *World, entity: EntityID,
		comptime Component: type,
		comptime name: []const u8,
	) !void {
		var old_archetype = world.archetypeByID(entity);
		const old_hash = old_archetype.hash;
		const new_hash = old_archetype.newHash(.remove, Component, name);
		if (new_hash == old_hash) return;

		const new_archetype_entry = try world.archetypes.getOrPut(world.allocator, new_hash);
		// old_archetype may become invalid after world.archetypes.getOrPut, so redefine it
		old_archetype = world.archetypeByID(entity);
		if (!new_archetype_entry.found_existing) {
			var new_archetype: *Archetype = new_archetype_entry.value_ptr;
			new_archetype.* = Archetype{.hash = 0};
			new_archetype.copyColumnsExcept(world.allocator, old_archetype, Component, name) catch |err| {
				std.debug.assert(world.archetypes.swapRemove(new_hash));
				return err;
			};
			new_archetype.calculateHash();
		}

		var new_archetype: *Archetype = new_archetype_entry.value_ptr;
		const new_row = try new_archetype.new(world.allocator, entity);
		const old_ptr = world.entities.get(entity).?;

		new_archetype.copyRowsExcept(
			old_archetype, new_row, old_ptr.row_index, Component, name
		) catch |err| {
			new_archetype.undoNew();
			return err;
		};

		new_archetype.entity_ids.items[new_row] = entity;

		const swapped_entity_id = old_archetype.entity_ids.getLast();
		old_archetype.removeRow(old_ptr.row_index);

		try world.entities.put(world.allocator, swapped_entity_id, old_ptr);
		try world.entities.put(world.allocator, entity, Pointer{
			.archetype_index = @intCast(new_archetype_entry.index),
			.row_index = new_row,
		});
		return;
	}

	pub inline fn getByEntity(
		world: *World, comptime EntityType: type, entity: *const Entity(EntityType),
		comptime field: std.meta.FieldEnum(EntityType),
	) *std.meta.fieldInfo(EntityType, field).type {
		const fieldInfo = std.meta.fieldInfo(EntityType, field);
		return world.getComponent(entity.id, fieldInfo.type, fieldInfo.name).?;
	}

	pub inline fn setByEntity(
		world: *World, comptime EntityType: type, entity: *const Entity(EntityType),
		comptime field: std.meta.FieldEnum(EntityType),
		value: std.meta.fieldInfo(EntityType, field).type,
	) !void {
		try world.setComponent(entity.id, std.meta.fieldInfo(EntityType, field).name, value);
	}

	fn new(world: *World) !u64 {
		const new_id = world.counter;
		world.counter += 1;

		var void_archetype = world.archetypes.getPtr(void_archetype_hash).?;
		const new_row = try void_archetype.new(world.allocator, new_id);
		const void_pointer = Pointer{
			.archetype_index = 0,
			.row_index = new_row,
		};

		world.entities.put(world.allocator, new_id, void_pointer) catch |err| {
			void_archetype.undoNew();
			return err;
		};

		return new_id;
	}

	pub fn remove(world: *World, entity_id: EntityID) bool {
		const archetype = world.archetypeByID(entity_id);
		const row_index = world.entities.get(entity_id).?.row_index;
		archetype.removeRow(row_index);
		return world.entities.remove(entity_id);
	}

	pub fn newEntity(world: *World, entity_data: anytype) error{OutOfMemory}!Entity(@TypeOf(entity_data)) {
		const EntityType = @TypeOf(entity_data);
		std.debug.assert(@typeInfo(EntityType) == .@"struct");

		const entity = Entity(EntityType){
			.world = world,
			.id = try world.new(),
		};

		inline for (std.meta.fields(EntityType)) |field| {
			try world.setComponent(entity.id, field.name, @field(entity_data, field.name));
		}

		return entity;
	}

	pub fn deinit(world: *World) void {
		for (world.archetypes.values()) |*archetype| {
			archetype.deinit(world.allocator);
		}

		world.entities.deinit(world.allocator);
		world.archetypes.deinit(world.allocator);
	}
};

pub fn MultiArrayList(comptime T: type) type {
	return struct {
        bytes: [*]align(@alignOf(T)) u8 = undefined,
        len: usize = 0,
        capacity: usize = 0,
		allocator: std.mem.Allocator,
		
        const Field = std.meta.FieldEnum(T);

        fn FieldType(comptime field: Field) type {
            return std.meta.fieldInfo(T, field).type;
        }

		pub fn init(allocator: std.mem.Allocator) @This() {
			return MultiArrayList(T){.allocator = allocator};
		}

        pub fn append(self: *@This(), elem: T) !void {
			return std.MultiArrayList(T).append(@ptrCast(@alignCast(self)), self.allocator, elem);
        }

        pub fn items(self: @This(), comptime field: Field) []FieldType(field) {
			const mal_ptr: *const std.MultiArrayList(T) = @ptrCast(@alignCast(&self));
            return std.MultiArrayList(T).slice(mal_ptr.*).items(field);
        }

        pub fn deinit(self: *@This()) void {
			return std.MultiArrayList(T).deinit(@ptrCast(@alignCast(self)), self.allocator);
        }
	};
}
