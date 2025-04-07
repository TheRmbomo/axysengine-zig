const std = @import("std");
const gl = @import("gl");

const App = @import("app/index.zig").App;
const EntityID = @import("ecs/world.zig").EntityID;
const primitives = @import("gl/primitives.zig");
const geometry_module = @import("gl/geometry.zig");
const glm = @import("glm/index.zig");
const shader_map = @import("main.zig").shader_map;

const Node = @import("app/node.zig").Node;
const Link = @import("app/link.zig").Link;

const eps = std.math.floatEps(f32);

pub fn createNode(app: *App) !EntityID {
    const circle_geometry = app.geometry_map.get("circle")
        orelse return error.MissingGeometry;

    // const square_geometry = app.geometry_map.get("square")
    //        orelse return error.MissingGeometry;

    const default_shader = app.shader_map.get("default")
        orelse return error.MissingShader;

    // const texture_shader = app.shader_map.get("texture")
    //        orelse return error.MissingShader;

    const font = app.font_map.get("default")
        orelse return error.MissingFont;

    const node_node_ptr: *App.NodeNode = try app.node_node_allocator.create();
    errdefer app.node_node_allocator.destroy(node_node_ptr);
    node_node_ptr.* = .{ .data = .{
        .ptr = node_node_ptr,
    } };

    app.nodes.append(node_node_ptr);
    errdefer app.nodes.remove(node_node_ptr);

    const text = try font.renderTextBlended("hello world", .{ .r = 0xFF, .g = 0x00, .b = 0x00 });
    const texture = gl.genTexture();
    gl.bindTexture(texture, .@"2d");
    gl.binding.texParameteri(gl.binding.TEXTURE_2D, gl.binding.TEXTURE_WRAP_S, gl.binding.CLAMP_TO_EDGE);
    gl.binding.texParameteri(gl.binding.TEXTURE_2D, gl.binding.TEXTURE_WRAP_T, gl.binding.CLAMP_TO_EDGE);
    gl.binding.texParameteri(gl.binding.TEXTURE_2D, gl.binding.TEXTURE_MIN_FILTER, gl.binding.NEAREST);
    gl.binding.texParameteri(gl.binding.TEXTURE_2D, gl.binding.TEXTURE_MAG_FILTER, gl.binding.NEAREST);
    gl.pixelStore(.unpack_row_length, @intCast(@divFloor(text.ptr.pitch, 4)));
    gl.textureImage2D(.@"2d", 0, .rgba, @intCast(text.ptr.w), @intCast(text.ptr.h), .bgra, .unsigned_byte, @ptrCast(text.ptr.pixels));

    // const text_aspect = @as(f32, @floatFromInt(text.ptr.w))/@as(f32, @floatFromInt(text.ptr.h));

    // 2*R/@sqrt(A*A + 1)
    // const text_factor = (2*0.5)/@sqrt(text_aspect*text_aspect + 1);

    const node_translate = (try app.screenToCamera(app.world_camera, app.mouse)).vec3(app.newDepth());

    const node_id = try app.world.newEntity(.{
        .node = &node_node_ptr.data,
        .holdable = {},
        .selectable = {},
        .text = text,
        .texture = texture,

        .collides = {},
        .collision_local_radius_sq = @as(f32, 0.25),

        .camera = app.world_camera,
        .color = glm.Vec3.blue,
        .geometry = circle_geometry,
        .primitive_type = primitives.circle.type,
        .shader = default_shader,

        .translate = node_translate,
        .rotate = @as(f32, 0),
        .scale = glm.Vec2.one,
        .local_translate = glm.Vec2.zero,
        .transform = glm.Mat4.identity,
        .inverse_transform = glm.Mat4.identity,
        .update_transform = {},
    });
    errdefer _ = app.remove(node_id);

    // const text_id = try app.world.newEntity(.{
    //     .camera = app.world_camera,
    //     .geometry = square_geometry,
    //     .primitive_type = primitives.square.type,
    //     .text = text,
    //     .texture = texture,
    //     .shader = texture_shader,
    //
    //     .translate = node_translate,
    //     .rotate = @as(f32, 0),
    //     .scale = glm.Vec2{
    //         .x = text_factor * text_aspect,
    //         .y = -text_factor,
    //     },
    //     .local_translate = glm.Vec2.zero,
    //     .transform = glm.Mat4.identity,
    //     .inverse_transform = glm.Mat4.identity,
    //     .update_transform = {},
    // });
    // errdefer _ = app.remove(text_id);

    // try app.prependTransparentRenderNode(text_id);
    try app.prependRenderNode(node_id);

    return node_id;
}

pub fn createActiveLink(app: *App, start_id: EntityID) !void {
    if (app.active_link) |active_link| {
        _ = active_link;
        return;
    }

    const square_geometry = app.geometry_map.get("square")
        orelse return error.MissingGeometry;

    const arrow_geometry = app.geometry_map.get("arrow")
        orelse return error.MissingGeometry;

    const default_shader = app.shader_map.get("default")
        orelse return error.MissingShader;

    const link_ptr: App.LinkPtr = try app.link_allocator.create();
    errdefer app.link_allocator.destroy(link_ptr);
    link_ptr.* = .{
        .id = undefined,
    };

    const start_link: *App.LinkEndNode = try app.link_end_node_allocator.create();
    errdefer app.link_end_node_allocator.destroy(start_link);
    start_link.* = .{ .data = .{
        .type = .out,
        .link = link_ptr,
        .node = undefined,
    } };

    link_ptr.end_a = start_link;

    const start_node = node: {
        const node = app.world.getComponent(start_id, *Node, "node")
            orelse return error.InvalidNode;
        break :node node.*;
    };

    start_link.data.node = start_node;
    start_node.links.append(start_link);
    errdefer start_node.links.remove(start_link);

    const link_stroke_id = try app.world.newEntity(.{
        .link = link_ptr,
        .update_link = {},
        .node_a = @as(?EntityID, start_id),
        .node_b = @as(?EntityID, null),

        .camera = app.world_camera,
        .color = glm.Vec3.green,
        .geometry = square_geometry,
        .primitive_type = primitives.square.type,
        .shader = default_shader,

        .translate = glm.Vec3{ .x = 0, .y = 0, .z = app.newDepth() },
        .rotate = @as(f32, 0),
        .scale = glm.Vec2.one,
        .local_translate = glm.Vec2.zero,
        .transform = glm.Mat4.identity,
        .inverse_transform = glm.Mat4.identity,
        .update_transform = {},
    });
    app.active_link = link_stroke_id;
    link_ptr.id = link_stroke_id;
    errdefer {
        _ = app.remove(link_stroke_id);
        app.active_link = null;
    }

    const arrow_a_id = try app.world.newEntity(.{
        .camera = app.world_camera,
        .color = glm.Vec3.green,
        .geometry = arrow_geometry,
        .primitive_type = primitives.arrow.type,
        .shader = default_shader,

        .translate = glm.Vec3{ .x = 0, .y = 0, .z = app.newDepth() },
        .rotate = @as(f32, 0),
        .scale = glm.Vec2.one,
        .local_translate = glm.Vec2.zero,
        .transform = glm.Mat4.identity,
        .inverse_transform = glm.Mat4.identity,
        .update_transform = {},
    });
    errdefer _ = app.remove(arrow_a_id);

    const arrow_b_id = try app.world.newEntity(.{
        .camera = app.world_camera,
        .color = glm.Vec3.green,
        .geometry = arrow_geometry,
        .primitive_type = primitives.arrow.type,
        .shader = default_shader,

        .translate = glm.Vec3{ .x = 0, .y = 0, .z = app.newDepth() },
        .rotate = @as(f32, 0),
        .scale = glm.Vec2.one,
        .local_translate = glm.Vec2.zero,
        .transform = glm.Mat4.identity,
        .inverse_transform = glm.Mat4.identity,
        .update_transform = {},
    });
    errdefer _ = app.remove(arrow_b_id);

    try app.world.setComponent(link_stroke_id, "arrow_a", arrow_a_id);
    try app.world.setComponent(link_stroke_id, "arrow_b", arrow_b_id);

    try app.appendRenderNode(arrow_a_id);
    try app.appendRenderNode(arrow_b_id);
    try app.appendRenderNode(link_stroke_id);
}

pub fn createSquare(app: *App, local_translate: glm.Vec2, translate: glm.Vec2, color: glm.Vec3) !void {
    const square_geometry = app.geometry_map.get("square")
        orelse return error.MissingGeometry;

    const default_shader = app.shader_map.get("default")
        orelse return error.MissingShader;

    const id = app.world.newEntity(.{
        .geometry = square_geometry,
        .shader = default_shader,

        .translate = translate.vec3(app.newDepth()),
        .rotate = @as(f32, 0),
        .scale = glm.Vec2{ .x = 10, .y = 10 },
        .local_translate = local_translate,
        .transform = glm.Mat4.identity,
        .inverse_transform = glm.Mat4.identity,
        .update_transform = {},

        .camera = app.screen_camera,
        .color = color,
        .primitive_type = primitives.square.type,
    }) catch return;
    errdefer _ = app.remove(id);

    try app.prependRenderNode(id);
}

pub fn createShape(app: *App, primitive: primitives.Primitive, translate: glm.Vec2, color: glm.Vec3) !void {
    const shader = app.shader_map.get("default")
        orelse return error.MissingShader;

    const geometry = try geometry_module.createGeometry(app.allocator, primitive);
    errdefer geometry.deinit(app.allocator);

    const id = try app.world.newEntity(.{
        .camera = app.world_camera,
        .color = color,
        .geometry = geometry,
        .primitive_type = primitive.type,
        .shader = shader,

        .translate = translate.vec3(app.newDepth()),
        .rotate = @as(f32, 0),
        .scale = glm.Vec2{ .x = 1, .y = 1 },
        .local_translate = glm.Vec2.zero,
        .transform = glm.Mat4.identity,
        .inverse_transform = glm.Mat4.identity,
        .update_transform = {},
    });
    errdefer _ = app.remove(id);

    try app.prependRenderNode(id);
}

// pub fn createText(
//     app: *App, primitive: primitives.Primitive,
//     translate: glm.Vec2, scale: glm.Vec2,
//     texture: gl.Texture
// ) !void {
//     const shader = app.shader_map.get("texture")
//         orelse return error.MissingShader;
//
//     const geometry = try geometry_module.createGeometry(app.allocator, primitive);
//     errdefer geometry.deinit(app.allocator);
//
//     const id = try app.world.newEntity(.{
//         .camera = app.world_camera,
//         .geometry = geometry,
//         .primitive_type = primitive.type,
//         .texture = texture,
//         .shader = shader,
//
//         .translate = translate.vec3(app.newDepth()),
//         .rotate = @as(f32, 0),
//         .scale = scale,
//         .local_translate = glm.Vec2.zero,
//         .transform = glm.Mat4.identity,
//         .inverse_transform = glm.Mat4.identity,
//         .update_transform = {},
//     });
//     errdefer _ = app.remove(id);
//
//     try app.prependTransparentRenderNode(id);
// }
