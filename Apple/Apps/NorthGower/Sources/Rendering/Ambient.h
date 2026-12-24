#pragma once
#include "Light.h"

constexpr sampler depthSampler(filter::nearest, address::clamp_to_edge);

inline float3 eyePosition(depth2d<float> depth, float2 uv, float2 angle) {
    float z = depth.sample(depthSampler, uv);
    float d = (NG_CAMERA_NEAR * NG_CAMERA_FAR) /
              (NG_CAMERA_NEAR * z + NG_CAMERA_FAR * (1.0 - z));
    return float3((uv * float2(2, -2) + float2(-1, 1)) * angle, -1) * d;
}

// Use the shallower depth change to avoid dark outlines beside the car.
// Nearby contacts live in camera space, so the radius is in metres even
// on the narrow portrait camera or a resized Catalyst window.
inline float contactShade(constant NGFrame &f, depth2d<float> depth, float2 uv, float2 pixel) {
    float2 angle = 1.0 / float2(length(float3(f.projection[0].x, f.projection[1].x, f.projection[2].x)),
                               length(float3(f.projection[0].y, f.projection[1].y, f.projection[2].y)));
    float3 p = eyePosition(depth, uv, angle);
    if (-p.z > 92.0) return 1.0;
    float2 dx = float2(pixel.x, 0), dy = float2(0, pixel.y);
    float3 l = p - eyePosition(depth, uv - dx, angle);
    float3 r = eyePosition(depth, uv + dx, angle) - p;
    float3 u = eyePosition(depth, uv - dy, angle) - p;
    float3 d = p - eyePosition(depth, uv + dy, angle);
    float3 n = normalize(cross(abs(l.z) < abs(r.z) ? l : r, abs(u.z) < abs(d.z) ? u : d));
    float phase = 6.2831853 * fract(52.982 * fract(dot(uv / pixel, float2(0.06711, 0.00584))));
    float2 ray = float2(cos(phase), sin(phase));
    float radius = min(78.0, 0.63 / (angle.y * pixel.y * -p.z));
    float sum = 0;
    for (int i = 0; i < 12; i++) {
        float t = (float(i) + 0.5) / 12.0;
        float2 point = uv + round(ray * (2.0 + t * t * radius)) * pixel;
        float3 delta = eyePosition(depth, point, angle) - p;
        float r2 = dot(delta, delta);
        float facing = (dot(delta, n) - 0.0024) * rsqrt(0.00018 + r2);
        sum += max(0.0, facing - 0.078) * max(0.0, 1.0 - r2 * 0.37);
        ray = float2(-0.73737 * ray.x - 0.67549 * ray.y, 0.67549 * ray.x - 0.73737 * ray.y);
    }
    return 1.0 - min(0.68, sum * 0.175) * (1.0 - smoothstep(49.0, 92.0, -p.z));
}
