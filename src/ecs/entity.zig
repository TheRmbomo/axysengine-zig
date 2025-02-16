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

		pub fn toPtrFields(entity: *const @This()) PointerFields(Type) {
			const fields = @typeInfo(Type).@"struct".fields;
			var item: PointerFields(Type) = undefined;
			inline for (fields) |field| @field(item, field.name) = entity.get(
				@field(std.meta.FieldEnum(Type), field.name)
			);
			return item;
		}
	};
}

inline fn fieldType(comptime Type: type, comptime field: std.meta.FieldEnum(Type)) type {
	return std.meta.fieldInfo(Type, field).type;
}

pub fn PointerFields(comptime Struct: type) type {
	const original_fields = @typeInfo(Struct).@"struct".fields;

	var pointer_fields: [original_fields.len]std.builtin.Type.StructField = undefined;
	for (original_fields, 0..) |field, i| {
		pointer_fields[i] = .{
			.name = field.name,
			.type = *field.type,
			.default_value_ptr = null,
			.is_comptime = false,
			.alignment = 1,
		};
	}

	return @Type(.{.@"struct" = .{
		.layout = .auto,
		.fields = &pointer_fields,
		.decls = &[_]std.builtin.Type.Declaration{},
		.is_tuple = false,
	}});
}
