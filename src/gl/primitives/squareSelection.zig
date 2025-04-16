const std = @import("std");

const Primitive = @import("./index.zig").Primitive;
const intersperseAttributes = @import("./index.zig").intersperseAttributes;

// At least 0x.8 to be larger than the base primitive radius
const inner_radius = 0x.88;
const stroke = 0x.08;
const outer_radius = inner_radius + stroke;

// 0x.4D : Preference
const edge = 0x.4D;

// Aliases
const I = inner_radius;
const O = outer_radius;
const E = edge;

pub const square_selection = Primitive{
    .type = .triangles,
    .array = &intersperseAttributes(2, &[_]f32{
        I, E,
        O, E,
        I, I,
        O, O,
        E, O,
        E, I,

        -I, E,
        -O, E,
        -I, I,
        -O, O,
        -E, O,
        -E, I,

        -I, -E,
        -O, -E,
        -I, -I,
        -O, -O,
        -E, -O,
        -E, -I,

        I, -E,
        O, -E,
        I, -I,
        O, -O,
        E, -O,
        E, -I,
    }, null),
    .indices = &[_]u32{
        0, 1, 2,
        2, 1, 3,
        3, 4, 2,
        2, 4, 5,

        6, 8, 7,
        7, 8, 9,
        9, 8, 10,
        10, 8, 11,

        12, 13, 14,
        14, 13, 15,
        15, 16, 14,
        14, 16, 17,

        18, 20, 19,
        19, 20, 21,
        21, 20, 22,
        22, 20, 23,
    },
};
