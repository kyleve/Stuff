#pragma once
#include "Light.h"

inline float hashSite(float2 p) {
    float3 a = fract(p.xyx * float3(0.1031, 0.103, 0.0973));
    a += dot(a, a.yzx + 33.33);
    return fract((a.x + a.y) * a.z);
}

inline float groundAt(float2 p, device const short *heights) {
    float2 uv = clamp(p + 1792.0, 0.0, 3583.999);
    int2 cell = int2(uv);
    int i = cell.y * 3585 + cell.x;
    float a = fract(uv.x), b = fract(uv.y);
    float cm = a + b <= 1.0
        ? heights[i] * (1.0 - a - b) + heights[i + 1] * a + heights[i + 3585] * b
        : heights[i + 3586] * (a + b - 1.0) + heights[i + 1] * (1.0 - b) + heights[i + 3585] * (1.0 - a);
    return 90.0 + cm * 0.01;
}

struct Plant {
    float4 position [[position]];
    float3 world;
    float2 uv;
    half3 tint;
    uint kind [[flat]];
};

vertex Plant plantVertex(uint id [[vertex_id]], uint instance [[instance_id]],
                         device const NGPlant *sites [[buffer(0)]], constant NGFrame &f [[buffer(2)]],
                         device const short *heights [[buffer(3)]]) {
    NGPlant plant = sites[instance];
    uint kind = uint(plant.attributes.y);
    float2 p = plant.root.xy, direction = plant.root.zw;
    float span = plant.attributes.x;
    float2 uv = corners[id % 6];
    float index = float(id / 6);
    float seed = hashSite(p + index * float2(23.59, 71.64));
    float angle = seed * 6.2831853;
    float2 ray = float2(cos(angle), sin(angle));
    float y;
    float3 tint;
    float v = uv.y;
    if (kind < 2) {
        bool corn = kind == 0;
        float count = max(1.0, round(span / (corn ? 4.1 : 3.2)));
        if (index >= count) return {float4(2,0,0,1), 0, 0, half3(0), kind};
        bool cut = f.season.x + f.season.y > 0;
        float height = cut ? (corn ? 0.33 : 0.18) : (corn ? 2.39 : 0.93);
        float2 lateral = float2(direction.y, -direction.x);
        float section = index + uv.x;
        p += direction * ((section / count - 0.5) * span);
        float h = hashSite(p);
        if (section > 0 && section < count) p += lateral * ((h - 0.5) * 0.18);
        float2 sight = f.eye.xz - f.focus.xz;
        float t = saturate(dot(p - f.focus.xz, sight) / max(0.01, dot(sight, sight)));
        float clear = smoothstep(2.2, 4.7, length(p - f.focus.xz - t * sight));
        y = groundAt(p, heights) + height * ((0.89 + h * 0.26) * v * clear - 0.094);
        p += lateral * (v * (h - 0.5) * height * 0.24);
        tint = (corn ? float3(0.45, 0.74, 0.45) : float3(0.28, 0.51, 0.29)) * (0.72 + 0.56 * seed);
        if (cut) uv.y *= 0.23;
    } else if (kind == 5) {
        // Allow leaf drifts to cross a road without lifting them above
        // a driveway ramp. Keep the seed independent of camera motion.
        float2 patch = float2(fract(seed * 58.32), fract(seed * 87.18)) - 0.5;
        p += patch * (2.3 * span + 2.9);
        float2 right = float2(ray.y, -ray.x);
        p += (ray * (uv.x - 0.5) + right * (uv.y - 0.5)) * (0.068 + 0.111 * fract(seed * 78.4));
        y = groundAt(p, heights) + 0.009;
        tint = f.season.y > 0 ? mix(float3(0.47,0.038,0.003), float3(0.768,0.37,0.023), seed)
                             : mix(float3(0.13,0.08,0.019), float3(0.43,0.27,0.064), seed);
    } else {
        bool wild = kind != 2;
        float width = wild ? 1.16 : 0.54;
        float height = kind == 4 ? 0.79 : (wild ? 0.52 : 0.145);
        height *= 0.76 + 0.59 * fract(seed * 91.8);
        float2 base = p + float2(fract(seed * 11.13) - 0.5, fract(seed * 19.43) - 0.5) * width;
        p = base + ray * ((uv.x - 0.5) * width * (0.3 + 0.57 * fract(seed * 314.1)));
        y = groundAt(p, heights) + height * (v - 0.19);
        p += float2(ray.y,-ray.x) * (v * height * (0.18 + 0.056 * sin(f.eye.w * 1.9 + p.x)));
        tint = (wild ? float3(0.42,0.566,0.26) : float3(0.462,0.591,0.71)) * (0.72 + seed * 0.6);
        if (f.season.y > 0) tint *= float3(1.56,0.96,0.54);
    }
    float3 world = float3(p.x, y, p.y);
    return {f.projection * float4(world, 1), world, float2(uv.x, 1.0 - uv.y),
            half3(tint * (0.55 + 0.45 * v)), kind};
}

fragment half4 plantFragment(Plant in [[stage_in]], constant NGFrame &f [[buffer(0)]],
                             texture2d<float> plant [[texture(0)]], depth2d<float> inner [[texture(3)]],
                             depth2d<float> outer [[texture(4)]], texturecube<float> street [[texture(6)]],
                             texture2d<float> daylight [[texture(19)]]) {
    if (f.pass.y > 0 && in.world.y < f.pass.x) discard_fragment();
    float4 sample = plant.sample(repeatSampler, in.uv);
    if (sample.a < 0.26) discard_fragment();
    float3 tint = sample.rgb * float3(in.tint);
    if (in.kind < 2 && f.season.x + f.season.y > 0) {
        float stem = dot(tint, float3(0.28,0.64,0.08));
        tint = f.season.y > 0 ? (stem + 0.036) * float3(2.34,1.51,0.57) : (stem + 0.041) * float3(0.68,1.57,0.29);
    }
    float3 light = daylight.sample(edgeSampler, in.world.xz / 3584.0 + 0.5).rgb;
    float sun = shadow(f, {inner, outer, street}, in.world, float3(0,1,0), light);
    float3 color = tint * (f.skylight.rgb * light.g + f.sunlight.rgb * (f.light.y * sun));
    return half4(half3(air(f, in.world, color)), half(smoothstep(0.24, 0.61, sample.a)));
}

struct Blade {
    float4 position [[position]];
    half3 tint;
};

vertex Blade turfVertex(uint id [[vertex_id]], uint instance [[instance_id]],
                        constant NGFrame &f [[buffer(2)]], device const short *heights [[buffer(3)]],
                        texture2d_array<float> mask [[texture(0)]]) {
    float2 cell = f.patch.zw + float2(instance % 40, instance / 40) - 20.0;
    float2 seed = cell + float(id / 3) * float2(2.7127, 8.8922);
    float2 p = cell + float2(hashSite(seed), hashSite(seed + 0.72));
    float r = distance(p, f.focus.xz);
    float2 tile = (p - f.patch.xy) / 128;
    int2 layer = clamp(int2(floor(tile)), int2(0), int2(2));
    float4 land = mask.sample(linearSampler, (fract(tile) * 128.0 + 1.0) / 130.0,
                              uint(layer.y * 3 + layer.x), level(0));
    if (r > 18 || land.r + land.b > 0.16 || land.g < 0.28) return {float4(2,0,0,1), half3(0)};
    float phase = hashSite(seed + 17.6), t = phase * 6.283;
    float2 slope = float2(sin(t), cos(t));
    bool peak = id % 3 == 2;
    float y = groundAt(p, heights) - 0.005;
    if (peak) {
        y += (0.044 + phase * 0.065) * (1 - smoothstep(9.0,18.0,r));
        p += slope * (0.033 + 0.013 * sin(2.0 * f.eye.w + cell.y));
    } else {
        p += float2(slope.y,-slope.x) * (id % 3 == 0 ? -0.006 : 0.006);
    }
    float3 tint = mix(float3(0.039,0.069,0.018), float3(0.186,0.257,0.051), phase);
    if (f.season.y > 0) tint *= float3(1.45,0.795,0.64);
    tint *= (f.skylight.rgb + f.sunlight.rgb * 0.39) * (peak ? 1.25 : 0.46);
    return {f.projection * float4(p.x, y, p.y, 1), half3(tint)};
}

fragment half4 bladeFragment(Blade in [[stage_in]]) {
    return half4(in.tint, 1);
}
