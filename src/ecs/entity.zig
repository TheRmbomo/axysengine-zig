const std = @import("std");
const World = @import("world.zig").World;
const EntityID = @import("world.zig").EntityID;

pub fn Entity(comptime Type: type) type {
	if (@typeInfo(Type) != .@"struct") {
		@compileError("Entity only supports structs");
	}

	return struct {
		world: *World,
		id: EntityID,

		pub inline fn set(
			entity: *const @This(),
			comptime field: std.meta.FieldEnum(Type),
			value: fieldType(Type, field),
		) !void {
			try entity.world.setByEntity(Type, entity, field, value);
		}

		pub inline fn get(
			entity: *const @This(),
			comptime field: std.meta.FieldEnum(Type),
		) *fieldType(Type, field) {
			return entity.world.getByEntity(Type, entity, field);
		}
	};
}

inline fn fieldType(comptime Type: type, comptime field: std.meta.FieldEnum(Type)) type {
	return std.meta.fieldInfo(Type, field).type;
}
