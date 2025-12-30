const std = @import("std");
const builtin = @import("builtin");
const jok = @import("jok");
const font = jok.font;
const j3d = jok.j3d;
const physfs = jok.vendor.physfs;
const zgui = jok.vendor.zgui;
const zmath = jok.vendor.zmath;
const zmesh = jok.vendor.zmesh;

var skybox_textures: [6]jok.Texture = undefined;
var skybox_tint_color: jok.ColorF = .white;

pub fn initSky(ctx: jok.Context) !void {
    skybox_textures[0] = try ctx.renderer().createTextureFromFile(
        ctx.allocator(),
        "images/skybox/cubemap_10.png",
        .static,
        true,
    );
    skybox_textures[1] = try ctx.renderer().createTextureFromFile(
        ctx.allocator(),
        "images/skybox/cubemap_11.png",
        .static,
        true,
    );
    skybox_textures[2] = try ctx.renderer().createTextureFromFile(
        ctx.allocator(),
        "images/skybox/cubemap_12.png",
        .static,
        true,
    );
    skybox_textures[3] = try ctx.renderer().createTextureFromFile(
        ctx.allocator(),
        "images/skybox/cubemap_13.png",
        .static,
        true,
    );
    skybox_textures[4] = try ctx.renderer().createTextureFromFile(
        ctx.allocator(),
        "images/skybox/cubemap_14.png",
        .static,
        true,
    );
    skybox_textures[5] = try ctx.renderer().createTextureFromFile(
        ctx.allocator(),
        "images/skybox/cubemap_15.png",
        .static,
        true,
    );
}

pub fn drawSky(b: *j3d.Batch) !void {
    try b.skybox(skybox_textures, skybox_tint_color);
}
