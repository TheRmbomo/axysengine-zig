const std = @import("std");
const Allocator = std.mem.Allocator;

const gl = @import("gl");
const sdl = @import("sdl2");

const App = @import("app/index.zig").App;
const Camera = @import("app/index.zig").OrthoCamera;
const Window = @import("app/index.zig").Window;
const Link = @import("app/Link.zig");
const Node = @import("app/Node.zig");
const world = @import("ecs/world.zig");
const EntityID = @import("ecs/world.zig").EntityID;
const entities = @import("entities/index.zig");
const createGeometry = @import("gl/geometry.zig").createGeometry;
const createText = @import("gl/text.zig").createText;
const shd = @import("gl/index.zig").shader;
const primitives = @import("gl/index.zig").primitives;
const glm = @import("glm/index.zig");
const init = @import("init.zig").init;
const springs = @import("springs.zig");
const systems = @import("systems/index.zig");
const ui = @import("ui.zig");

pub fn main() !void {
    var gpa = std.heap.GeneralPurposeAllocator(.{}){};
    const allocator = gpa.allocator();
    try runApp(allocator);
}

fn runApp(allocator: Allocator) !void {
    const window_width, const window_height = .{1280, 720};

    const window, const sdl_context = try init(window_width, window_height);
    defer sdl.quit();
    defer sdl.ttf.quit();
    defer window.destroy();
    defer sdl.c.SDL_GL_DeleteContext(sdl_context);

    var app = try App.init(allocator, .{
        .width = @as(i32, window_width),
        .height = @as(i32, window_height),
        .sdl_id = window,
    });
    defer app.deinit();

    app.onLeftDown = leftDown;
    app.onLeftUp = leftUp;
    app.onLeftCick = leftClick;
    app.onRightDown = rightDown;
    app.onRightClick = rightClick;

    app.onRightDrag = rightDrag;

    // app.onMouseMove = mouseMove;

    try app.registerFont("default", "assets/sesame-futura.ttf", 0x80);
    const default_font = app.font_map.get("default").?;
    _ = default_font;

    const default_program = gl.createProgram();
    gl.attachShader(default_program, try shd.compile(shd.default_vertex, .vertex, allocator));
    gl.attachShader(default_program, try shd.compile(shd.default_fragment, .fragment, allocator));
    gl.linkProgram(default_program);

    const default_shader = shd.Shader{
        .program = default_program,
        .locations = &[_]?u32{
            gl.getUniformLocation(default_program, "u_mvp"),
            gl.getUniformLocation(default_program, "u_color"),
        },
        .load = struct {
            pub fn load(
                ctx: shd.Shader.Context,
                _app: *const App, shader: *const shd.Shader, id: EntityID, transform: *const glm.Mat4,
            ) !void {
                const camera_id = _app.world.getComponent(id, EntityID, "camera").?;
                const camera = _app.world.matchComponents(camera_id.*, struct{
                    view_projection_matrix: *glm.Mat4,
                }).?;

                camera.view_projection_matrix.mul(transform).load(shader.locations[0]);

                if (ctx.get("color")) |color_ptr| {
                    const color: *const glm.Vec3 = @ptrCast(@alignCast(color_ptr));
                    gl.uniform3fv(shader.locations[1], &[_][3]f32{ color.toArray() });
                }
            }
        }.load,
    };

    try app.registerShader("default", default_shader);

    const texture_program = gl.createProgram();
    gl.attachShader(texture_program, try shd.compile(shd.texture_vertex, .vertex, allocator));
    gl.attachShader(texture_program, try shd.compile(shd.texture_fragment, .fragment, allocator));
    gl.linkProgram(texture_program);

    const texture_shader = shd.Shader{
        .program = texture_program,
        .locations = &[_]?u32{
            gl.getUniformLocation(texture_program, "u_mvp"),
            gl.getUniformLocation(texture_program, "u_tex"),
        },
        .load = struct {
            pub fn load(
                _: shd.Shader.Context,
                _app: *const App, shader: *const shd.Shader, id: EntityID, transform: *const glm.Mat4,
            ) !void {
                const l_tex = gl.getUniformLocation(shader.program, "u_tex");

                const camera_id = _app.world.getComponent(id, EntityID, "camera").?;

                const camera = _app.world.matchComponents(camera_id.*, struct{
                    view_projection_matrix: *glm.Mat4,
                }).?;

                camera.view_projection_matrix.mul(transform).load(shader.locations[0]);

                const texture = _app.world.getComponent(id, gl.Texture, "texture").?;

                gl.activeTexture(.texture_0);
                gl.bindTexture(texture.*, .@"2d");
                gl.uniform1i(l_tex, 0);
            }
        }.load,
    };

    try app.registerShader("texture", texture_shader);

    try app.registerGeometry("square", primitives.square);
    try app.registerGeometry("square_lines", primitives.square_lines);
    try app.registerGeometry("circle", primitives.circle);
    try app.registerGeometry("arrow", primitives.arrow);
    try app.registerGeometry("circle_selection", primitives.circle_selection);
    try app.registerGeometry("square_selection", primitives.square_selection);

    try entities.createSquare(&app, .{ .x = 0.5, .y = 0.5 }, .{ .x = 10, .y = 10 }, .white);
    try entities.createSquare(&app, .{ .x = -0.5, .y = 0.5 }, .{
        .x = @as(f32, @floatFromInt(window_width)) - 10,
        .y = 10,
    }, .green);
    try entities.createSquare(&app, .{ .x = -0.5, .y = -0.5 }, .{
        .x = @as(f32, @floatFromInt(window_width)) - 10,
        .y = @as(f32, @floatFromInt(window_height)) - 10,
    }, .blue);
    try entities.createSquare(&app, .{ .x = 0.5, .y = -0.5 }, .{
        .x = 10,
        .y = @as(f32, @floatFromInt(window_height)) - 10
    }, .red);

    // const square_geometry = app.geometry_map.get("square").?;
    //
    // const text = (try createText(
    //     default_font, "qfpA", .blue,
    //     @intFromFloat(400), @intFromFloat(400),
    // )).?;

    // const text_id = app.world.newEntity(.{
    //     .camera = app.screen_camera,
    //     .geometry = square_geometry,
    //     .shader = texture_shader,
    //
    //     .translate = glm.Vec3{
    //         .x = @as(f32, @floatFromInt(window_width))/2,
    //         .y = @as(f32, @floatFromInt(window_height))/2,
    //         .z = app.newDepth(),
    //     },
    //     .rotate = @as(f32, 0),
    //     .scale = glm.Vec2{ .x = 400, .y = 400 },
    //     .local_translate = glm.Vec2.zero,
    //     .transform = glm.Mat4.identity,
    //     .inverse_transform = glm.Mat4.identity,
    //     .update_transform = {},
    // }) catch return;
    // errdefer _ = app.remove(text_id);
    //
    // try app.prependRenderNode(text_id);
    //
    // try app.world.setComponent(text_id, "text", text.surface);
    // try app.world.setComponent(text_id, "texture", text.texture);

    try entities.createTextBox(&app);

    var timer = try std.time.Timer.start();
    var previous = timer.read();
    while (app.running) {
        const now = timer.read();
        const dt = now - previous;
        previous = now;

        // const dt_s = @as(f32, @floatFromInt(dt))/std.time.ns_per_s;

        app.update(dt);

        try systems.updateDrag(&app);

        try systems.updateLinks(&app);
        try systems.updateTextBoxes(&app);

        systems.updateTransforms(&app);

        try systems.updateCameras(&app);

        try systems.findIntersections(&app);

        try systems.render(&app, now);
    }
}

fn leftDown(app: *App, _: sdl.MouseButtonEvent) !void {
    const hovered_id = app.hovered orelse return;

    if (app.world.hasFlag(hovered_id, "selected")) {
        const selections = try app.world.queryIds(struct{selected: void}, null);
        defer selections.deinit();

        for (selections.items) |id| try hold(app, id);
    } else try hold(app, hovered_id);
}

fn hold(app: *App, id: EntityID) !void {
    if (!app.world.hasFlag(id, "holdable")) return;

    app.world.setFlag(id, "held") catch return;

    const item_data = app.world.matchComponents(id, struct{
        translate: *glm.Vec3,
        camera: *EntityID,
    }) orelse return;

    item_data.translate.z = app.newDepth();

    var offset = item_data.translate.vec2();
    offset.subWith(&try app.screenToCamera(item_data.camera.*, app.mouse));

    app.world.setFlag(id, "update_transform") catch {};
    app.world.setComponent(id, "hold_offset", offset) catch {};

    const render_node = app.world.getComponent(id, *App.RenderNode, "render_node")
        orelse return;

    app.render_list.remove(render_node.*);
    app.render_list.prepend(render_node.*);
}

fn leftUp(app: *App, _: sdl.MouseButtonEvent) !void {
    var held_query_list = try app.world.query(systems.HeldQuery, null);
    defer held_query_list.deinit();

    for (held_query_list.items) |held| {
        try app.world.unsetFlag(held.id, "held");
        try app.world.removeComponent(held.id, glm.Vec2, "hold_offset");
    }
}

var camera_position_on_right_click: glm.Vec2 = .zero;

fn leftClick(app: *App, _: sdl.MouseButtonEvent) !void {
    const mods = sdl.getModState();
    const ctrl = (
        mods.storage & (
            @intFromEnum(sdl.KeyModifierBit.left_control)
            | @intFromEnum(sdl.KeyModifierBit.right_control)
        )
    ) != 0;

    if (app.hovered) |hovered_id| {
        if (app.world.hasFlag(hovered_id, "selectable")) selectable: {
            if (app.active_link) |active_link_id| {
                if (!ctrl) try connectLink(app, active_link_id, hovered_id);
                break :selectable;
            }

            // Before add selected
            if (!ctrl) {
                if (app.world.hasFlag(hovered_id, "text_box") and app.world.hasFlag(hovered_id, "selected")) {
                    if (app.input_focused) |old_focused| {
                        app.world.unsetFlag(old_focused, "focused") catch {};
                    }

                    try app.world.setFlag(hovered_id, "focused");
                    app.input_focused = hovered_id;
                }

                deselectAll(app, hovered_id);
            }

            try app.world.setFlag(hovered_id, "selected");
        }
    } else {
        if (!ctrl) deselectAll(app, null);
    }
}

fn deselectAll(app: *App, except_id: ?EntityID) void {
    const selections = app.world.queryIds(struct{selected: void}, null) catch return;
    defer selections.deinit();

    for (selections.items) |id| {
        if (except_id != null and id == except_id) continue;

        if (app.input_focused == id) app.input_focused = null;
        app.world.unsetFlag(id, "selected") catch {};
        app.world.unsetFlag(id, "focused") catch {};
    }
}

fn rightDown(app: *App, _: sdl.MouseButtonEvent) !void {
    const translate = app.world.getComponent(app.world_camera, glm.Vec3, "translate")
        orelse return error.InvalidCamera;
    camera_position_on_right_click = translate.vec2();
}

fn rightClick(app: *App, _: sdl.MouseButtonEvent) !void {
    if (app.hovered) |hovered_id| {
        if (app.active_link) |active_link_id| {
            try connectLink(app, active_link_id, hovered_id);
        } else try entities.createActiveLink(app, hovered_id);
    } else {
        const node_id = try entities.createNode(app);
        if (app.active_link) |active_link_id| {
            try connectLink(app, active_link_id, node_id);
        }
    }
}

fn connectLink(app: *App, link_id: EntityID, node_id: EntityID) !void {
    if (!app.world.hasFlag(node_id, "linkable"))
        return error.InvalidNode;

    const link_ptr = app.world.getComponent(link_id, App.LinkPtr, "link")
        orelse return error.MissingLink;

    const link = app.world.matchComponents(link_id, struct{
        node_a: *?EntityID,
        node_b: *?EntityID,
    }) orelse return error.InvalidLink;

    const node_a = link.node_a.*;
    const node_b = link.node_b.*;

    // Maybe allow self-connections later
    if (node_id == node_a or node_id == node_b) {
        return error.SelfConnection;
    }

    if (node_b == null)
        link.node_b.* = node_id
    else if (node_a == null)
        link.node_a.* = node_id
    else return error.AlreadyConnected;

    const node_ptr = app.world.getComponent(node_id, *Node, "node")
        orelse return error.InvalidNode;

    const end_link: *App.LinkEndNode = try app.link_end_node_allocator.create();
    errdefer {
        link_ptr.*.end_b = null;
        node_ptr.*.links.remove(end_link);
        app.link_end_node_allocator.destroy(end_link);
    }
    end_link.* = .{ .data = .{
        .type = .in,
        .link = link_ptr.*,
        .node = undefined,
    } };
    link_ptr.*.end_b = end_link;
    end_link.data.node = node_ptr.*;
    node_ptr.*.links.append(end_link);

    app.active_link = null;

    try app.world.setFlag(link_id, "update_link");
}

fn rightDrag(app: *App, _: sdl.MouseMotionEvent) !void {
    const start = try app.screenToCamera(app.world_camera, app.mouse_last_pressed_right.?.position);
    var current = try app.screenToCamera(app.world_camera, app.mouse);
    current.subWith(&start);

    const final = camera_position_on_right_click.add(&current);
    try app.world.setComponent(app.world_camera, "translate", final.vec3(0));
    try app.world.setFlag(app.world_camera, "update_transform");
    try app.world.setFlag(app.world_camera, "update_projection");
}

test {
    std.testing.refAllDecls(@This());

    try runApp(std.testing.allocator);
}
