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

var sandTexture: jok.Texture = undefined;

const TERRAIN_SCALE: f32 = 60;
const NUM_CHUNKS: f32 = 10;
const CHUNK_SIZE: f32 = 1 / NUM_CHUNKS;
const DETAILED_SHAPE_SIZE: f32 = 16; // this is sqrt(number of detailed shape verticies)
const SHAPE_SIZE: f32 = 4; // this is sqrt(number of shape verticies)

const Chunk = struct {
    shape: zmesh.Shape = undefined,
    detailedShape: zmesh.Shape = undefined,
    isDetailedShapeGenerated: bool = false,
    pos: @Vector(2, f32) = .{ 0, 0 },

    pub const noise_gen = znoise.FnlGenerator{
        .fractal_type = .domain_warp_progressive,
        .frequency = 25.0,
        .octaves = 8,
        .lacunarity = 0.0012,
    };

    pub fn uvToPos(uv: *const [2]f32, position: *[3]f32, userdata: ?*anyopaque) callconv(.c) void {
        const posData = @as(*struct { f32, f32 }, @ptrCast(@alignCast(userdata.?)));
        position[0] = (uv[0] * CHUNK_SIZE + posData[0]) * TERRAIN_SCALE;
        position[2] = (uv[1] * CHUNK_SIZE + posData[1]) * TERRAIN_SCALE;
        if (uv[0] == 0 or uv[0] == 1) {
            const beforeVertexY = @trunc(uv[1] / (1 / SHAPE_SIZE)) / SHAPE_SIZE;
            const afterVertexY = @trunc(uv[1] / (1 / SHAPE_SIZE) + 1) / SHAPE_SIZE;
            const percentBetween: f32 = (uv[1] - beforeVertexY) / (1 / SHAPE_SIZE);
            const beforeVertexHeight = 0.007 * Chunk.noise_gen.noise2(position[0] / TERRAIN_SCALE, beforeVertexY * CHUNK_SIZE + posData[1]) * TERRAIN_SCALE;
            const afterVertexHeight = 0.007 * Chunk.noise_gen.noise2(position[0] / TERRAIN_SCALE, afterVertexY * CHUNK_SIZE + posData[1]) * TERRAIN_SCALE;
            const lerpedHeight: f32 = (afterVertexHeight - beforeVertexHeight) * percentBetween + beforeVertexHeight;
            position[1] = lerpedHeight;
        } else if (uv[1] == 0 or uv[1] == 1) {
            const beforeVertexX = @trunc(uv[0] / (1 / SHAPE_SIZE)) / SHAPE_SIZE;
            const afterVertexX = @trunc(uv[0] / (1 / SHAPE_SIZE) + 1) / SHAPE_SIZE;
            const percentBetween: f32 = (uv[0] - beforeVertexX) / (1 / SHAPE_SIZE);
            const beforeVertexHeight = 0.007 * Chunk.noise_gen.noise2(beforeVertexX * CHUNK_SIZE + posData[0], position[2] / TERRAIN_SCALE) * TERRAIN_SCALE;
            const afterVertexHeight = 0.007 * Chunk.noise_gen.noise2(afterVertexX * CHUNK_SIZE + posData[0], position[2] / TERRAIN_SCALE) * TERRAIN_SCALE;
            const lerpedHeight: f32 = (afterVertexHeight - beforeVertexHeight) * percentBetween + beforeVertexHeight;
            position[1] = lerpedHeight;
        } else {
            position[1] = 0.007 * Chunk.noise_gen.noise2(position[0] / TERRAIN_SCALE, position[2] / TERRAIN_SCALE) * TERRAIN_SCALE;
        }
    }

    pub fn init(ctx: jok.Context, posX: f32, posY: f32) !Chunk {
        sandTexture = try ctx.renderer().createTextureFromFile(
            ctx.allocator(),
            "images/sand.png",
            .static,
            false,
        );
        var posData = .{ posX, posY };
        var shape = zmesh.Shape.initParametric(
            uvToPos,
            SHAPE_SIZE,
            SHAPE_SIZE,
            &posData,
        );
        shape.invert(0, 0);
        shape.computeNormals();
        return Chunk{ .shape = shape, .pos = @Vector(2, f32){ posX, posY } };
    }

    pub fn generateDetailedShape(t: *Chunk) void {
        var posData = .{ t.pos[0], t.pos[1] };
        var shape = zmesh.Shape.initParametric(
            uvToPos,
            DETAILED_SHAPE_SIZE,
            DETAILED_SHAPE_SIZE,
            &posData,
        );
        shape.invert(0, 0);
        shape.computeNormals();
        t.detailedShape = shape;
        t.isDetailedShapeGenerated = true;
    }

    pub fn draw(t: Chunk, b: *j3d.Batch, lighting_opt: j3d.LightingOption, isDetailed: bool) !void {
        try b.shape(
            if (isDetailed) t.detailedShape else t.shape,
            null,
            .{
                .lighting = lighting_opt,
                .color = .{ .r = 0.722, .g = 0.565, .b = 0.255 },
                // .texture = sandTexture,
                .shading_method = .flat,
            },
        );
    }
};

pub const Terrain = struct {
    chunks: [NUM_CHUNKS][NUM_CHUNKS]Chunk,
    activeChunks: std.AutoHashMap(@Vector(2, usize), bool),

    pub fn init(ctx: jok.Context) !Terrain {
        var chunks: [NUM_CHUNKS][NUM_CHUNKS]Chunk = undefined;
        for (0..NUM_CHUNKS) |i| {
            for (0..NUM_CHUNKS) |j| {
                chunks[i][j] = try Chunk.init(ctx, @as(f32, @floatFromInt(i)) * CHUNK_SIZE, @as(f32, @floatFromInt(j)) * CHUNK_SIZE);
            }
        }
        const activeChunks = std.AutoHashMap(@Vector(2, usize), bool).init(ctx.allocator());
        return Terrain{ .chunks = chunks, .activeChunks = activeChunks };
    }

    fn isChunkPosValid(x: i32, y: i32) bool {
        return !(x < 0 or x >= NUM_CHUNKS or y < 0 or y >= NUM_CHUNKS);
    }

    pub fn updateChunks(t: *Terrain, ctx: jok.Context, cameraPos: @Vector(3, f32)) !void {
        _ = ctx;
        const cameraChunkX: i32 = @intFromFloat(cameraPos[0] / TERRAIN_SCALE / CHUNK_SIZE);
        const cameraChunkY: i32 = @intFromFloat(cameraPos[1] / TERRAIN_SCALE / CHUNK_SIZE);
        if (!isChunkPosValid(cameraChunkX, cameraChunkY))
            return;
        const chunkPos: @Vector(2, usize) = .{ @intCast(cameraChunkX), @intCast(cameraChunkY) };
        t.activeChunks.clearRetainingCapacity();
        for (0..5) |i| {
            for (0..5) |j| {
                if (isChunkPosValid(@as(i32, @intCast(chunkPos[0] + i)) - 2, @as(i32, @intCast(chunkPos[1] + j)) - 2)) {
                    if (!t.chunks[chunkPos[0] + i - 2][chunkPos[1] + j - 2].isDetailedShapeGenerated) {
                        Chunk.generateDetailedShape(&t.chunks[chunkPos[0] + i - 2][chunkPos[1] + j - 2]);
                    }
                    try t.activeChunks.put(@Vector(2, usize){ chunkPos[0] + i - 2, chunkPos[1] + j - 2 }, true);
                }
            }
        }
    }

    pub fn drawTerrain(t: Terrain, b: *j3d.Batch, lighting_opt: j3d.LightingOption) !void {
        for (0..NUM_CHUNKS) |i| {
            for (0..NUM_CHUNKS) |j| {
                try t.chunks[i][j].draw(b, lighting_opt, t.activeChunks.contains(@Vector(2, usize){ i, j }));
            }
        }
    }
};
