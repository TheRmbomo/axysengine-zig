const std = @import("std");
const gl = @import("gl");

const expectApproxEqAbsDeep = @import("../testing/expectApproxEqAbsDeep.zig").expectApproxEqAbsDeep;
const Vec2 = @import("vec.zig").Vec2;
const Vec4 = @import("vec.zig").Vec4;

const eps = std.math.floatEps(f32);

pub const Mat3 = struct {
    data: [3][3]f32,

    pub const identity = Mat3{ .data = .{
        .{1, 0, 0},
        .{0, 1, 0},
        .{0, 0, 1}
    } };
};

pub const Mat4 = struct {
    data: [4][4]f32,

    pub const zero = Mat4{ .data = .{
        .{0, 0, 0, 0},
        .{0, 0, 0, 0},
        .{0, 0, 0, 0},
        .{0, 0, 0, 0}
    } };

    pub const identity = @This(){ .data = .{
        .{1, 0, 0, 0},
        .{0, 1, 0, 0},
        .{0, 0, 1, 0},
        .{0, 0, 0, 1}
    } };

    pub fn translate(x: f32, y: f32, z: f32) @This() { return .{ .data = .{
        .{1, 0, 0, 0},
        .{0, 1, 0, 0},
        .{0, 0, 1, 0},
        .{x, y, z, 1},
    } }; }

    pub fn rotate(r: f32) @This() { return .{ .data = .{
        .{std.math.cos(r), -std.math.sin(r), 0, 0},
        .{std.math.sin(r), std.math.cos(r), 0, 0},
        .{0, 0, 1, 0},
        .{0, 0, 0, 1},
    } }; }

    pub fn scale(x: f32, y: f32, z: f32) @This() { return .{ .data = .{
        .{x, 0, 0, 0},
        .{0, y, 0, 0},
        .{0, 0, z, 0},
        .{0, 0, 0, 1},
    } }; }

    pub fn orthographic(left: f32, right: f32, bottom: f32, top: f32) @This() {
        const rml = 1/(right-left);
        const tmb = 1/(top-bottom);

        return .{ .data = .{
            .{2 * rml, 0, 0, 0},
            .{0, 2 * tmb, 0, 0},
            .{0, 0, 1, 0},
            .{-(right + left) * rml, -(top + bottom) * tmb, 0, 1},
        } };
    }

    pub fn orthographicSymmetric(width: f32, height: f32) @This() {
        return Mat4.scale(1/width, 1/height, 1);
    }

    pub fn determinant(matrix: *const @This()) f32 {
        const m = &matrix.data;

        return (
            m[0][0]*m[1][1]*m[2][2]*m[3][3]
            - m[0][0]*m[1][1]*m[2][3]*m[3][2]
            - m[0][0]*m[1][2]*m[2][1]*m[3][3]
            + m[0][0]*m[1][2]*m[2][3]*m[3][1]
            + m[0][0]*m[1][3]*m[2][1]*m[3][2]
            - m[0][0]*m[1][3]*m[2][2]*m[3][1]

            - m[0][1]*m[1][0]*m[2][2]*m[3][3]
            + m[0][1]*m[1][0]*m[2][3]*m[3][2]
            + m[0][1]*m[1][2]*m[2][0]*m[3][3]
            - m[0][1]*m[1][2]*m[2][3]*m[3][0]
            - m[0][1]*m[1][3]*m[2][0]*m[3][2]
            + m[0][1]*m[1][3]*m[2][2]*m[3][0]

            + m[0][2]*m[1][0]*m[2][1]*m[3][3]
            - m[0][2]*m[1][0]*m[2][3]*m[3][1]
            - m[0][2]*m[1][1]*m[2][0]*m[3][3]
            + m[0][2]*m[1][1]*m[2][3]*m[3][0]
            + m[0][2]*m[1][3]*m[2][0]*m[3][1]
            - m[0][2]*m[1][3]*m[2][1]*m[3][0]

            - m[0][3]*m[1][0]*m[2][1]*m[3][2]
            + m[0][3]*m[1][0]*m[2][2]*m[3][1]
            + m[0][3]*m[1][1]*m[2][0]*m[3][2]
            - m[0][3]*m[1][1]*m[2][2]*m[3][0]
            - m[0][3]*m[1][2]*m[2][0]*m[3][1]
            + m[0][3]*m[1][2]*m[2][1]*m[3][0]
            );
    }

    test determinant {
        const m = Mat4{ .data = .{
            .{2,5,4,3},
            .{1,1,5,9},
            .{9,2,1,5},
            .{0,7,0,1},
        } };
        try std.testing.expectEqual(m.determinant(), 1602);
    }

    pub fn inverse(self: *const @This()) @This() {
        var mat = @This().identity;
        mat.inverseOf(self);
        return mat;
    }

    pub fn inverseOf(m1_matrix: *@This(), m2_matrix: *const @This()) void {
        const det = m2_matrix.determinant();
        if (std.math.approxEqAbs(f32, det, 0, eps)) {
            m1_matrix.* = .zero;
            return;
        }

        const m1 = &m1_matrix.data;
        const m2 = &m2_matrix.data;

        const mt = m2.*;

        const v1322 = mt[1][3]*mt[2][2];
        const v1223 = mt[1][2]*mt[2][3];
        const v1321 = mt[1][3]*mt[2][1];
        const v1123 = mt[1][1]*mt[2][3];
        const v1221 = mt[1][2]*mt[2][1];
        const v1122 = mt[1][1]*mt[2][2];
        const v0110 = mt[0][1]*mt[1][0];
        const v1021 = mt[1][0]*mt[2][1];
        const v1220 = mt[1][2]*mt[2][0];
        const v1120 = mt[1][1]*mt[2][0];
        const v1320 = mt[1][3]*mt[2][0];
        const v0130 = mt[0][1]*mt[3][0];
        const v0230 = mt[0][2]*mt[3][0];
        const v0231 = mt[0][2]*mt[3][1];
        const v0233 = mt[0][2]*mt[3][3];
        const v0330 = mt[0][3]*mt[3][0];
        const v0331 = mt[0][3]*mt[3][1];
        const v0332 = mt[0][3]*mt[3][2];
        const v1022 = mt[1][0]*mt[2][2];
        const v1023 = mt[1][0]*mt[2][3];
        const v2233 = mt[2][2]*mt[3][3];
        const v1332 = mt[1][3]*mt[3][2];
        const v1233 = mt[1][2]*mt[3][3];
        const v0023 = mt[0][0]*mt[2][3];
        const v0120 = mt[0][1]*mt[2][0];
        const v0021 = mt[0][0]*mt[2][1];
        const v0011 = mt[0][0]*mt[1][1];
        const v0031 = mt[0][0]*mt[3][1];

        m1[0][0] = -v1322*mt[3][1] + v1223*mt[3][1] + v1321*mt[3][2] - v1123*mt[3][2] - v1221*mt[3][3] + v1122*mt[3][3];
        m1[0][1] =  v0331*mt[2][2] - v0231*mt[2][3] - v0332*mt[2][1] + mt[0][1]*mt[2][3]*mt[3][2] + v0233*mt[2][1] - mt[0][1]*v2233;
        m1[0][2] = -v0331*mt[1][2] + v0231*mt[1][3] + v0332*mt[1][1] - mt[0][1]*v1332 - v0233*mt[1][1] + mt[0][1]*v1233;
        m1[0][3] =  mt[0][3]*v1221 - mt[0][2]*v1321 - mt[0][3]*v1122 + mt[0][1]*v1322 + mt[0][2]*v1123 - mt[0][1]*v1223;
        m1[1][0] =  v1322*mt[3][0] - v1223*mt[3][0] - v1320*mt[3][2] + v1023*mt[3][2] + v1220*mt[3][3] - v1022*mt[3][3];
        m1[1][1] = -v0330*mt[2][2] + v0230*mt[2][3] + v0332*mt[2][0] - v0023*mt[3][2] - v0233*mt[2][0] + mt[0][0]*v2233;
        m1[1][2] =  v0330*mt[1][2] - v0230*mt[1][3] - v0332*mt[1][0] + mt[0][0]*v1332 + v0233*mt[1][0] - mt[0][0]*v1233;
        m1[1][3] = -mt[0][3]*v1220 + mt[0][2]*v1320 + mt[0][3]*v1022 - mt[0][0]*v1322 - mt[0][2]*v1023 + mt[0][0]*v1223;
        m1[2][0] = -v1321*mt[3][0] + v1123*mt[3][0] + v1320*mt[3][1] - v1023*mt[3][1] - v1120*mt[3][3] + v1021*mt[3][3];
        m1[2][1] =  v0330*mt[2][1] - v0130*mt[2][3] - v0331*mt[2][0] + v0023*mt[3][1] + v0120*mt[3][3] - v0021*mt[3][3];
        m1[2][2] = -v0330*mt[1][1] + v0130*mt[1][3] + v0331*mt[1][0] - v0031*mt[1][3] - v0110*mt[3][3] + v0011*mt[3][3];
        m1[2][3] =  mt[0][3]*v1120 - mt[0][1]*v1320 - mt[0][3]*v1021 + mt[0][0]*v1321 + v0110*mt[2][3] - mt[0][0]*v1123;
        m1[3][0] =  v1221*mt[3][0] - v1122*mt[3][0] - v1220*mt[3][1] + v1022*mt[3][1] + v1120*mt[3][2] - v1021*mt[3][2];
        m1[3][1] = -v0230*mt[2][1] + v0130*mt[2][2] + v0231*mt[2][0] - v0031*mt[2][2] - v0120*mt[3][2] + v0021*mt[3][2];
        m1[3][2] =  v0230*mt[1][1] - v0130*mt[1][2] - v0231*mt[1][0] + v0031*mt[1][2] + v0110*mt[3][2] - v0011*mt[3][2];
        m1[3][3] = -mt[0][2]*v1120 + mt[0][1]*v1220 + mt[0][2]*v1021 - mt[0][0]*v1221 - v0110*mt[2][2] + mt[0][0]*v1122;

        m1_matrix.mulWithScalar(@as(comptime_float, 1)/det);
    }

    test inverseOf {
        var m = Mat4{ .data = .{
            .{2,0,1,0},
            .{0,1,0,0},
            .{0,0,1,0},
            .{0,1,0,2},
        } };

        m.inverseOf(&m);
        try expectApproxEqAbsDeep([4][4]f32{
            .{0.5, 0,  -0.5, 0},
            .{0,   1,   0,   0},
            .{0,   0,   1,   0},
            .{0,  -0.5, 0,   0.5},
        }, m.data, eps);
    }

    pub fn mul4x1With(m: *const @This(), v: *Vec4) void {
        const t = v.*;
        v.* = undefined;
        inline for (0..4) |col| inline for (0..4) |row| {
            @field(v, Vec4.field(row)) += m.data[col][row]*@field(t, Vec4.field(col));
        };
    }

    test mul4x1With {
        const m = Mat4{ .data = .{
            .{2,0,1,0},
            .{0,1,0,0},
            .{0,0,1,0},
            .{0,1,0,2},
        } };
        var v = Vec4{ .x = 5, .y = 1, .z = 0, .w = 1 };

        m.mul4x1With(&v);
        try expectApproxEqAbsDeep([4]f32{10, 2, 5, 2}, v.toArray(), eps);
    }

    pub fn mulWithScalar(matrix: *@This(), c: f32) void {
        inline for (0..4) |col| inline for (0..4) |row| {
            matrix.data[col][row] *= c;
        };
    }

    test mulWithScalar {
        var m = Mat4{ .data = .{
            .{2,0,1,0},
            .{0,1,0,0},
            .{0,0,1,0},
            .{0,1,0,2},
        } };
        m.mulWithScalar(2);
        try expectApproxEqAbsDeep([4][4]f32{
            .{4,0,2,0},
            .{0,2,0,0},
            .{0,0,2,0},
            .{0,2,0,4},
        }, m.data, eps);
    }

    pub fn mul(a: *const @This(), b: *const @This()) @This() {
        var result = Mat4.zero;
        inline for (0..4) |col| inline for (0..4) |row| inline for (0..4) |i| {
            result.data[col][row] += a.data[i][row]*b.data[col][i];
        };
        return result;
    }

    test mul {
        const m1 = Mat4{ .data = .{
            .{2,0,1,0},
            .{0,1,0,0},
            .{0,0,1,0},
            .{0,1,0,2},
        } };
        const m2 = Mat4{ .data = .{
            .{3,0,0,1},
            .{0,2,0,0},
            .{0,0,2,0},
            .{1,0,0,3},
        } };
        try expectApproxEqAbsDeep([4][4]f32{
            .{6,1,3,2},
            .{0,2,0,0},
            .{0,0,2,0},
            .{2,3,1,6},
        }, m1.mul(&m2).data, eps);
    }

    pub fn mulOf(a: *@This(), b: *const @This(), c: *const @This()) void {
        a.* = undefined;
        inline for (0..4) |col| inline for (0..4) |row| inline for (0..4) |i| {
            a.data[col][row] += b.data[i][row]*c.data[col][i];
        };
    }

    test mulOf {
        var m = Mat4.zero;
        const m1 = Mat4{ .data = .{
            .{2,0,1,0},
            .{0,1,0,0},
            .{0,0,1,0},
            .{0,1,0,2},
        } };
        const m2 = Mat4{ .data = .{
            .{3,0,0,1},
            .{0,2,0,0},
            .{0,0,2,0},
            .{1,0,0,3},
        } };
        m.mulOf(&m1, &m2);
        try expectApproxEqAbsDeep([4][4]f32{
            .{6,1,3,2},
            .{0,2,0,0},
            .{0,0,2,0},
            .{2,3,1,6},
        }, m.data, eps);
    }

    pub fn mulWith(a: *@This(), b: *const @This()) void {
        const t = a.data;
        a.* = undefined;
        inline for (0..4) |col| inline for (0..4) |row| inline for (0..4) |i| {
            a.data[col][row] += t[i][row]*b.data[col][i];
        };
    }

    test mulWith {
        var m1 = Mat4{ .data = .{
            .{2,0,1,0},
            .{0,1,0,0},
            .{0,0,1,0},
            .{0,1,0,2},
        } };
        const m2 = Mat4{ .data = .{
            .{3,0,0,1},
            .{0,2,0,0},
            .{0,0,2,0},
            .{1,0,0,3},
        } };
        m1.mulWith(&m2);

        try expectApproxEqAbsDeep([4][4]f32{
            .{6,1,3,2},
            .{0,2,0,0},
            .{0,0,2,0},
            .{2,3,1,6},
        }, m1.data, eps);
    }

    pub fn load(self: *const @This(), location: ?u32) void {
        gl.uniformMatrix4fv(location, false, &[_][4][4]f32{self.data});
    }

    pub fn format(
        self: @This(),
        comptime _: []const u8,
        _: std.fmt.FormatOptions,
        writer: anytype,
    ) !void {
        _ = try writer.print("\nMat4{{ {d:9.6} {d:9.6} {d:9.6} {d:9.6}\n", .{
            self.data[0][0], self.data[1][0], self.data[2][0], self.data[3][0],
        });
        _ = try writer.print("      {d:9.6} {d:9.6} {d:9.6} {d:9.6}\n", .{
            self.data[0][1], self.data[1][1], self.data[2][1], self.data[3][1],
        });
        _ = try writer.print("      {d:9.6} {d:9.6} {d:9.6} {d:9.6}\n", .{
            self.data[0][2], self.data[1][2], self.data[2][2], self.data[3][2],
        });
        _ = try writer.print("      {d:9.6} {d:9.6} {d:9.6} {d:9.6} }}", .{
            self.data[0][3], self.data[1][3], self.data[2][3], self.data[3][3],
        });
    }
};

