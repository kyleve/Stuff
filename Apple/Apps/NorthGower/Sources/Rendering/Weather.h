#pragma once
#include "Plants.h"

struct Particle {
    float4 position [[position]];
    float2 uv;
    half4 tint;
};

inline float3 acrossCamera(constant NGFrame &f) {
    return normalize(float3(f.projection[0].x, f.projection[1].x, f.projection[2].x));
}

inline float3 aboveCamera(constant NGFrame &f) {
    return normalize(float3(f.projection[0].y, f.projection[1].y, f.projection[2].y));
}

vertex Particle lampVertex(uint id [[vertex_id]], uint i [[instance_id]],
                           constant NGFrame &f [[buffer(2)]], constant NGLamp *lights [[buffer(5)]]) {
    float2 uv = corners[id] - 0.5;
    float3 p;
    float size;
    float4 tint;
    if (i < 4) {
        bool front = i < 2;
        float side = (i % 2 == 0 ? -1 : 1);
        float3 local = front ? f.headlamp.xyz : f.marker.xyz;
        // The Powell car has only one lamp at each end.
        if (local.x == 0 && side < 0) uv = float2(0);
        local.x *= side;
        float z = ((front ? f.inverseFront : f.inverseRear) * float4(f.eye.xyz, 1)).z;
        float brightness = front ? f.motion.x * smoothstep(0.0, 1.6, local.z - z)
            : (f.motion.y + f.motion.z) * smoothstep(0.0, 1.2, z - local.z);
        // Bias along the sight line so the flare clears the lens
        // without sliding off its center in a three-quarter view.
        p = mix(((front ? f.front : f.rear) * float4(local, 1)).xyz, f.eye.xyz, 0.009);
        size = front ? 1.41 : 0.87;
        tint = front ? float4(1.0,0.78,0.47,brightness*0.32) : float4(1.0,0.027,0.014,brightness*0.096);
    } else {
        NGLamp lamp = lights[i - 4];
        bool porch = lamp.lamp.w < 10;
        p = mix(lamp.lamp.xyz, f.eye.xyz, 0.009);
        size = porch ? 3.03 : 7.33 + f.weather.x * 3.37;
        tint = float4(1.0,0.7,0.32,f.sky.z * (porch ? 0.82 : 1.29));
    }
    p += (acrossCamera(f) * uv.x + aboveCamera(f) * uv.y) * size;
    return {f.projection * float4(p, 1), uv, half4(tint)};
}

fragment half4 lampFragment(Particle in [[stage_in]]) {
    float d = length(in.uv);
    float halo = 4.6 * exp(-d * d * 4570.0) + 0.23 * exp(-d * 12.1) + 0.094 * exp(-d * 7.9);
    return half4(in.tint.rgb * in.tint.a * half(halo), 1);
}

vertex Particle stormVertex(uint id [[vertex_id]], uint i [[instance_id]],
                            constant NGFrame &f [[buffer(2)]]) {
    float2 uv = corners[id] - 0.5;
    float t = f.eye.w;
    float2 random = float2(hashSite(float2(i, 17.5)), hashSite(float2(i, 53.1)));
    float seed = hashSite(float2(i, 0.19));
    float3 p;
    bool rain = f.weather.z > 0;
    bool spray = i < NG_SPRAY_COUNT;
    float width, height, alpha;
    float3 color;
    if (spray) {
        // Follow the trailing axle, even in reverse. As in the browser's
        // spray.glsl, each droplet falls under gravity and fans out as it fades.
        float speed = abs(f.motion.w);
        float direction = sign(f.motion.w);
        float life = fract(seed + t * (2.2 + random.y));
        float age = life * (0.28 + 0.14 * random.y);
        float travel = (2.5 + 0.57 * speed) * age;
        float2 tyre = direction > 0 ? f.tyres.zw : f.tyres.xy;
        float side = i % 2 == 0 ? -1.0 : 1.0;
        float x = side * (tyre.x + tyre.y + (random.x - 0.39) * (2 * tyre.y + age * 2.48));
        float y = 0.047 + (1.38 + 1.46 * random.y) * age - 4.9 * age * age;
        float z = direction * (f.focus.w + 0.14 + travel);
        p = (f.spray * float4(x, y, z, 1)).xyz;
        height = 0.051 + 0.41 * life;
        width = 1.4 * height;
        float fade = f.weather.x * (1.0 - life);
        alpha = 0.048 * fade * fade * smoothstep(3.0, 17.0, speed);
        float red = direction > 0 ? saturate(f.motion.y + f.motion.z) * exp(-2.6 * travel) : 0.0;
        color = mix(float3(0.33,0.38,0.45) * (1 - 0.65 * f.sky.y), float3(1.0,0.06,0.01), red);
    } else {
        // Wrap world-space rain around the camera without dragging a
        // fixed layer across the screen when the driver turns.
        float fall = rain ? 14.2 : 1.13 + seed * 1.26;
        float sway = rain ? 0.0 : sin(t * 1.6 + seed * 374.0) * 0.45;
        float3 field = float3(random.x, seed, random.y) * float3(38, 18, 38);
        field += float3(1.32 * t + sway, -t * fall, t * 0.28 + sway);
        float3 volume = float3(38, 18, 38);
        p = f.eye.xyz + (fract((field - f.eye.xyz) / volume) - 0.5) * volume;
        float d = distance(p, f.eye.xyz);
        float fade = smoothstep(0.48, 2.4, d) * (1.0 - smoothstep(13.0, 18.5, d));
        width = rain ? 0.011 + 0.0011 * d : 0.018 + seed * 0.035;
        height = rain ? 0.16 + 0.23 * seed : width;
        alpha = fade * (rain ? 0.24 : 0.83);
        float3 local = (f.inverseFront * float4(p,1)).xyz;
        float2 dHull = f.joints.pivots.z == 0.0 ? abs(local.xz)
            : vehicleDistance((f.inverseCar * float4(p, 1)).xz, f.joints);
        if (all(dHull < f.hull.xy - float2(0.1, 0.24)) && local.y < f.hull.z) alpha = 0;
        float forward = f.headlamp.z - local.z;
        float2 offset = float2(abs(local.x), local.y) - f.headlamp.xy;
        float beam = f.motion.x * (1.0 - smoothstep(0.0, 4.2, length(offset) - 0.21 * forward)) * step(0.0, forward);
        color = mix(float3(0.86,0.925,1.05), float3(0.56,0.66,0.92), f.sky.y) + float3(1.0,0.79,0.56) * beam;
    }
    float3 down = rain && !spray ? float3(0.09,-1,0.025) : aboveCamera(f);
    p += acrossCamera(f) * uv.x * width + down * uv.y * height;
    return {f.projection * float4(p, 1), uv, half4(half3(color), half(alpha))};
}

fragment half4 stormFragment(Particle in [[stage_in]]) {
    float opacity = 1 - smoothstep(0.025, 0.25, dot(in.uv, in.uv));
    return half4(in.tint.rgb, in.tint.a * half(opacity));
}

vertex Particle treadVertex(uint id [[vertex_id]], uint i [[instance_id]],
                            device const float4x4 *tracks [[buffer(0)]], constant NGFrame &f [[buffer(2)]]) {
    float2 uv = corners[id % 6];
    uint side = id >= 6 ? 2 : 0;
    float4 point = tracks[2 * i + uint(uv.y)][side + uint(uv.x)];
    return {f.projection * float4(point.xyz, 1), float2(uv.x, point.w), half4(0.087,0.104,0.139,0.45)};
}

fragment half4 treadFragment(Particle in [[stage_in]]) {
    float x = abs(in.uv.x - 0.5);
    float rib = min(abs(x - 0.17), abs(x - 0.33));
    float channel = fract(in.uv.y * 4 + x * 3.0);
    float detail = min(smoothstep(0.01,0.042,rib), smoothstep(0.18,0.28,channel));
    return half4(in.tint.rgb, in.tint.a * half((0.41 + 0.59 * detail) * (1.0 - smoothstep(0.399,0.49,x))));
}
