const std = @import("std");
const builtin = @import("builtin");
const jok = @import("jok");
const font = jok.font;
const j3d = jok.j3d;
const physfs = jok.vendor.physfs;
const zgui = jok.vendor.zgui;
const zmath = jok.vendor.zmath;
const zmesh = jok.vendor.zmesh;

const Terrain = @import("terrain.zig").Terrain;
const sky = @import("sky.zig");

pub const jok_window_size = jok.config.WindowSize{
    .custom = .{ .width = 1920, .height = 1080 },
};

var batchpool: j3d.BatchPool(64, false) = undefined;
var camera: j3d.Camera = undefined;
var cube: zmesh.Shape = undefined;
var tex: jok.Texture = undefined;
var texcoords = [_][2]f32{
    .{ 0, 1 },
    .{ 0, 0 },
    .{ 1, 0 },
    .{ 1, 1 },
    .{ 1, 1 },
    .{ 0, 1 },
    .{ 0, 0 },
    .{ 1, 0 },
};

var light_pos1: [3]f32 = undefined;
var light_pos2: [3]f32 = undefined;
var terrain: Terrain = undefined;

pub fn init(ctx: jok.Context) !void {
    std.log.info("game init", .{});

    if (!builtin.cpu.arch.isWasm()) {
        try physfs.mount("assets", "", true);
    }

    batchpool = try @TypeOf(batchpool).init(ctx);

    camera = j3d.Camera.fromPositionAndTarget(
        .{
            .perspective = .{
                .fov = std.math.pi / 4.0,
                .aspect_ratio = ctx.getAspectRatio(),
                .near = 0.1,
                .far = 500,
            },
        },
        [_]f32{ 0, 1, -2 },
        [_]f32{ 0, 0, 0 },
    );
    cube = zmesh.Shape.initCube();
    cube.computeNormals();
    cube.texcoords = texcoords[0..];
    tex = try ctx.renderer().createTextureFromFile(
        ctx.allocator(),
        "images/cube.png",
        .static,
        false,
    );
    terrain = try .init(ctx);
    try sky.initSky(ctx);
}

pub fn event(ctx: jok.Context, e: jok.Event) !void {
    const S = struct {
        var is_viewing: bool = false;
        const mouse_speed: f32 = 0.0025;
    };

    switch (e) {
        .mouse_button_down => |me| {
            if (me.button == .right) {
                try ctx.window().setRelativeMouseMode(true);
                S.is_viewing = true;
            }
        },
        .mouse_button_up => |me| {
            if (me.button == .right) {
                try ctx.window().setRelativeMouseMode(false);
                S.is_viewing = false;
            }
        },
        .mouse_motion => |me| {
            if (S.is_viewing) {
                camera.rotateBy(
                    S.mouse_speed * me.delta.y,
                    S.mouse_speed * me.delta.x,
                );
            }
        },
        else => {},
    }
}

pub fn update(ctx: jok.Context) !void {
    // camera movement
    const kbd = jok.io.getKeyboardState();
    const distance = if (kbd.isPressed(.left_shift)) ctx.deltaSeconds() * 8 else ctx.deltaSeconds() * 4;
    if (kbd.isPressed(.w)) {
        camera.moveBy(.forward, distance);
    }
    if (kbd.isPressed(.s)) {
        camera.moveBy(.backward, distance);
    }
    if (kbd.isPressed(.a)) {
        camera.moveBy(.left, distance);
    }
    if (kbd.isPressed(.d)) {
        camera.moveBy(.right, distance);
    }

    // update dynamic terrain mesh
    try terrain.updateChunks(ctx, @Vector(3, f32){ camera.position[0], camera.position[2], camera.position[1] });
}

pub fn draw(ctx: jok.Context) !void {
    try ctx.renderer().clear(.rgb(77, 77, 77));

    var b = try batchpool.new(.{ .camera = camera, .triangle_sort = .simple });
    // b.trs = zmath.mul(
    //     zmath.translation(-0.5, -0.5, -0.5),
    //     zmath.mul(
    //         zmath.scaling(0.5, 0.5, 0.5),
    //         zmath.rotationY(ctx.seconds() * std.math.pi),
    //     ),
    // );
    var lighting_opt: j3d.lighting.LightingOption = .{};
    light_pos1[0] = std.math.sin(ctx.seconds()) * 40;
    light_pos1[1] = 30;
    light_pos1[2] = 0;
    const v = zmath.mul(
        zmath.f32x4(-40, 40, 0, 1),
        zmath.rotationY(ctx.seconds()),
    );
    light_pos2[0] = v[0];
    light_pos2[1] = v[1];
    light_pos2[2] = v[2];
    lighting_opt.lights_num = 1;
    lighting_opt.lights[0] = .{
        .point = .{
            .position = zmath.f32x4(40, 120, 0, 1),
            .diffuse = zmath.f32x4(1.0, 1.0, 0.7, 1),
            .attenuation_linear = 0.0001,
            .attenuation_quadratic = 0.00001,
        },
    };
    // lighting_opt.lights[1] = .{
    //     .point = .{
    //         .diffuse = zmath.f32x4(1.0, 1.0, 0.7, 1),
    //         .position = zmath.f32x4(light_pos2[0], light_pos2[1], light_pos2[2], 1),
    //         .attenuation_linear = 0.002,
    //         .attenuation_quadratic = 0.001,
    //     },
    // };

    try sky.drawSky(b);
    try terrain.drawTerrain(ctx, b, lighting_opt);
    // try b.shape(
    //     cube,
    //     null,
    //     .{ .texture = tex },
    // );
    b.submit();
}

pub fn quit(ctx: jok.Context) void {
    _ = ctx;
    std.log.info("game quit", .{});

    cube.deinit();
    batchpool.deinit();
}
