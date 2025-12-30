const std = @import("std");
const builtin = @import("builtin");
const jok = @import("jok");
const font = jok.font;
const j3d = jok.j3d;
const physfs = jok.vendor.physfs;
const zgui = jok.vendor.zgui;
const zmath = jok.vendor.zmath;
const zmesh = jok.vendor.zmesh;
const znoise = jok.vendor.znoise;

const BACKGROUND_SIZE: f32 = 4;
const PADDING_SIZE = (BACKGROUND_SIZE - 1) / 2;
const TERRAIN_SCALE: f32 = 1;

const Terrain = struct {
    terrain: zmesh.Shape = undefined,
    noise_gen: znoise.FnlGenerator = .{
        .fractal_type = .fbm,
        .frequency = 2.0,
        .octaves = 5,
        .lacunarity = 2.02,
    },
    pub fn uvToPos(uv: *const [2]f32, position: *[3]f32, userdata: ?*anyopaque) callconv(.c) void {
        _ = userdata;
        position[0] = uv[0] * TERRAIN_SCALE;
        position[1] = 0.1 * .noise_gen.noise2(uv[0], uv[1]) * TERRAIN_SCALE;
        position[2] = uv[1] * TERRAIN_SCALE;
    }
};
pub fn bgUvToPos(uv: *const [2]f32, position: *[3]f32, userdata: ?*anyopaque) callconv(.c) void {
    _ = userdata;
    const scaledX = uv[0] * BACKGROUND_SIZE - PADDING_SIZE;
    const scaledY = uv[1] * BACKGROUND_SIZE - PADDING_SIZE;
    if (scaledX > 0 and scaledX < 1 and scaledY > 0 and scaledY < 1) {
        position[0] = scaledX * TERRAIN_SCALE;
        position[1] = 0.1 * noise_gen.noise2(scaledX, scaledY) * TERRAIN_SCALE;
        position[2] = scaledY * TERRAIN_SCALE;
        return;
    }
    position[0] = scaledX * TERRAIN_SCALE;
    position[1] = 0.1 * noise_gen.noise2(scaledX, scaledY) * TERRAIN_SCALE;
    position[2] = scaledY * TERRAIN_SCALE;
}

pub fn initTerrain(ctx: jok.Context) !void {
    _ = ctx;
    terrain = .initParametric(
        uvToPos,
        50,
        50,
        null,
    );
    terrain.translate(-0.5, 0, -0.5);
    terrain.invert(0, 0);
    terrain.computeNormals();

    backgroundTerrain = .initParametric(
        bgUvToPos,
        50,
        50,
        null,
    );
    backgroundTerrain.translate(-0.5 * BACKGROUND_SIZE + PADDING_SIZE, 0, -0.5 * BACKGROUND_SIZE + PADDING_SIZE);
    backgroundTerrain.invert(0, 0);
    backgroundTerrain.computeNormals();
}

pub fn drawTerrain(b: *j3d.Batch, lighting_opt: j3d.LightingOption) !void {
    try b.shape(
        terrain,
        null,
        .{
            .lighting = lighting_opt,
            .color = .{
                .r = 0.749,
                .g = 0.7294,
                .b = 0.4862,
            },
            .shading_method = .gouraud,
        },
    );
    try b.shape(
        backgroundTerrain,
        null,
        .{
            .lighting = lighting_opt,
            .color = .{
                .r = 0.7019,
                .g = 0.6549,
                .b = 0.5254,
            },
            .shading_method = .gouraud,
        },
    );
}
