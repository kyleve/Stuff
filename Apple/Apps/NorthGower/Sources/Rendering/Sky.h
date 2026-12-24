#pragma once
#include "Scene.h"

constexpr sampler panoramaSampler(s_address::repeat, t_address::clamp_to_edge, filter::linear, mip_filter::linear);

inline float stars(float3 d) {
    // Stars stay still as the panorama turns to follow the setting sun.
    float2 st = float2(atan2(d.z, d.x) * 133.53, asin(d.y) * 120.0);
    float2 cell = floor(st);
    float h = fract(sin(dot(cell, float2(35.37, 13.63))) * 22794.0);
    float2 star = fract(st) - float2(0.225, 0.346) - fract(h * float2(851.0, 632.0)) * 0.35;
    float shine = (0.043 + 0.23 * pow(fract(312.9 * h), 3.0)) * step(0.989, h);
    return shine * smoothstep(0.022, 0.19, d.y) * exp(-dot(star, star) * 51.0);
}

inline float3 atmosphere(constant NGFrame &frame, float3 d, texture2d<float> sky) {
    float3 sun = frame.sun.xyz, horizon = frame.haze.rgb;
    float slope = frame.sun.w, twilight = frame.sky.x, night = frame.sky.y, overcast = frame.sky.w;
    float u = (atan2(d.z, d.x) - atan2(sun.z, sun.x)) / 6.2831853 + 0.595;
    float v = atan2(d.y * slope, length(d.xz)) / 1.5707963;
    // The longitude jumps by one full turn at the back of the sphere.
    // A wrapped derivative prevents a pale vertical seam.
    float2 uv = float2(u, 1.0 - clamp(v, 0.001, 0.999));
    float2 dx = dfdx(uv), dy = dfdy(uv);
    dx.x -= round(dx.x);
    dy.x -= round(dy.x);
    float3 encoded = sky.sample(panoramaSampler, uv, gradient2d(dx, dy)).rgb;
    float3 c = (exp2(encoded * 6.0) - 1.0) * float3(0.205, 0.217, 0.214);
    c.g += max(c.b - c.r, 0.0) * 0.108;
    float facing = max(0.0, dot(d, sun));
    // The original panorama includes a sun behind one cloud. Roll off
    // its high radiance before lowering the disc away from that cloud.
    float low = 1.0 - smoothstep(0.565, 0.605, sun.y);
    float peak = max(c.r, max(c.g, c.b));
    c /= 1.0 + low * max(0.0, peak - 0.58) / 1.13;
    float a = max(0.0, d.y);
    float cloud = smoothstep(0.215, 0.519, encoded.r);
    if (twilight > 0.0) {
        float edge = pow(max(0.0, dot(normalize(d.xz), normalize(sun.xz))), 3.0);
        float3 top = mix(float3(0.12, 0.189, 0.386), float3(0.023, 0.059, 0.183), smoothstep(0.09, 0.53, a));
        float3 band = mix(float3(0.93, 0.36, 0.195), float3(2.59, 0.81, 0.161), edge);
        float3 dusk = mix(band, top, 1.0 - exp(-a * (6.5 - 1.6 * edge)));
        float breaks = smoothstep(0.05, 0.72, encoded.b);
        float3 mist = float3(1.0, 0.334, 0.22) * (0.162 + 0.689 * edge) + float3(0.058, 0.038, 0.093);
        float3 veil = mix(mist * (0.66 + 0.39 * breaks), float3(0.069, 0.052, 0.120), smoothstep(0.04, 0.49, a));
        dusk = mix(dusk, veil, cloud * 0.83) + band * pow(edge, 9.0) * 0.67 * exp(-a * 19.7);
        c = mix(c, dusk, twilight);
    }
    if (night > 0.0) {
        float3 blue = mix(float3(0.067, 0.105, 0.203), float3(0.005, 0.015, 0.052), 1.0 - exp(-a * 6.8));
        blue = blue * (1.19 - cloud * 0.6) + float3(0.049, 0.026, 0.016) * exp(-a * 8.0);
        c = mix(c, blue + float3(0.84, 0.905, 1.0) * stars(d) * (1.0 - cloud), night);
    }
    float3 disc = mix(float3(32.0, 30.0, 26.0), float3(12.0, 4.2, 1.0), twilight);
    float halo = 0.07 * pow(facing, 61.0) + 0.32 * pow(facing, 871.0);
    c += disc * low * smoothstep(-0.005, 0.108, sun.y) * halo;
    c += disc * smoothstep(0.999977, 0.999995, facing);
    if (overcast > 0.0) {
        float3 grey = mix(float3(0.46, 0.55, 0.68), float3(0.15, 0.2, 0.3), 1.0 - exp(-a * 3.7));
        grey *= 1.06 - 0.45 * twilight;
        float3 cloudBank = mix(float3(0.079, 0.105, 0.16), float3(0.008, 0.016, 0.04), 1.0 - exp(-a * 6.1));
        grey = mix(grey, cloudBank, night) * (1.28 - cloud * 0.44);
        c = mix(c, grey, mix(overcast, 0.94, night));
    }
    float clear = mix(smoothstep(-0.016, 0.125, d.y), smoothstep(-0.058, 0.033, d.y), twilight);
    return mix(horizon, c, clear);
}
