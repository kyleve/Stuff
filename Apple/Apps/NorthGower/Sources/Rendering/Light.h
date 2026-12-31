#pragma once
#include "Scene.h"

constexpr sampler tileSampler(address::repeat, filter::linear, mip_filter::linear, max_anisotropy(4));
constexpr sampler repeatSampler(address::repeat, filter::linear, mip_filter::linear);
constexpr sampler edgeSampler(address::clamp_to_edge, filter::linear, mip_filter::linear);
constexpr sampler linearSampler(address::clamp_to_edge, filter::linear);
constexpr sampler shadowSampler(address::clamp_to_edge, filter::linear, compare_func::less_equal);

struct LightMaps {
    depth2d<float> inner;
    depth2d<float> outer;
};

struct Pixel {
    float4 position [[position]];
    float3 world;
    float3 normal;
    half4 tint;
    float2 uv;
    float2 patch;
    float room [[flat]];
};

inline float positiveMod(float value, float period) {
    return value - floor(value / period) * period;
}

inline float2 screenUV(float4 clip) {
    return clip.xy / clip.w * float2(0.5, -0.5) + 0.5;
}

inline float3 air(constant NGFrame &frame, float3 world, float3 color) {
    float3 ray = world - frame.eye.xyz;
    float d = length(ray);
    float scatter = pow(saturate(dot(ray / max(d, 0.01), frame.sun.xyz)), 5.0);
    float extinction = d * frame.haze.w;
    float3 mist = frame.haze.rgb;
    if (frame.weather.y > 0.0) {
        float banks = 0.92 + 0.22 * sin(world.x * 0.062 + world.z * 0.031 + frame.eye.w * 0.23);
        float ground = 1.0 - smoothstep(91.0, 105.0, world.y);
        extinction *= mix(1.0, banks * (0.64 + ground * 0.57), frame.weather.y);
    }
    float haze = 1.0 - exp(-extinction * extinction - min(d, 480.0) * (0.000275 + 0.00065 * scatter));
    return mix(color, mist + float3(0.09, 0.053, 0.01) * scatter * (1.0 - frame.sky.y), haze);
}

inline float shadeMap(depth2d<float> map, float4 projection, float bias) {
    float2 uv = screenUV(projection);
    if (any(abs(uv - 0.5) > 0.499)) return 1.0;
    float2 jump = float2(0.78 / float(map.get_width()), 0.0);
    float d = projection.z - bias;
    return 0.25 * (map.sample_compare(shadowSampler, uv - jump.xy, d) +
                   map.sample_compare(shadowSampler, uv + jump.xy, d) +
                   map.sample_compare(shadowSampler, uv - jump.yx, d) +
                   map.sample_compare(shadowSampler, uv + jump.yx, d));
}

inline float shadow(constant NGFrame &frame, LightMaps maps, float3 p, float3 n, float3 baked) {
    float r = length(p - frame.focus.xyz);
    float stored = mix(1.0 - 0.36 * (1.0 - baked.g), baked.r,
        smoothstep(0.67, 0.99, dot(normalize(float3(0.73, 0.74, 0.64)), frame.light.xyz)));
    if (r > 67.0 || frame.pass.z > 0.5) return stored;
    float shade = 1.0;
    if (r < 13.5) {
        shade = shadeMap(maps.inner, frame.shadow * float4(p + n * 0.012, 1), 0.000064);
    }
    if (r > 10.5) {
        float farShade = shadeMap(maps.outer, frame.outerShadow * float4(p + n * 0.055, 1), 0.00026);
        shade = mix(shade, farShade, smoothstep(10.5, 13.5, r));
    }
    return mix(shade, stored, smoothstep(47.0, 67.0, r));
}

// Lamp positions, pivot heights and beam directions share the car's
// pitched coordinate frame. The two lamps illuminate the verge separately.
inline float3 artificialLight(constant NGFrame &f, constant NGLamp *lamps, float3 world, float3 n) {
    float3 light = 0;
    if (f.motion.x > 0.0 || f.motion.z > 0.0) {
        float3 p = (f.inverseFront * float4(world, 1)).xyz;
        float3 normal = (f.inverseFront * float4(n, 0)).xyz;
        if (p.z < f.headlamp.z && f.motion.x > 0.0) {
            float forward = f.headlamp.z - p.z;
            float reach = 1.0 - smoothstep(27.0, 70.0, forward);
            int first = f.headlamp.x == 0.0 ? 0 : -1;
            for (int i = first; i <= 1; i += 2) {
                float3 ray = p - float3(f.headlamp.x * i, f.headlamp.y, f.headlamp.z);
                float2 cone = (ray.xy + float2(-0.025 * i, 0.045) * forward)
                            / (float2(0.31, 0.152) * forward + 0.21);
                float intensity = reach * (1.0 - smoothstep(0.36, 1.22, length(cone)));
                float grazing = max(0.13, -dot(normal, normalize(ray)));
                light += float3(1.0, 0.869, 0.64) * intensity * grazing * mix(294.0, 148.0, f.season.z) / (12.0 + dot(ray, ray));
            }
        }
        if (f.joints.pivots.z != 0.0 && f.motion.z > 0.0) {
            p = (f.inverseRear * float4(world, 1)).xyz;
            normal = (f.inverseRear * float4(n, 0)).xyz;
        }
        if (p.z > f.marker.z - 0.25 && p.z < f.marker.z + 4.4) {
            float3 ray = float3(abs(p.x), p.y, p.z) - f.marker.xyz;
            light += float3(0.29, 0.014, 0.003) * f.motion.z * smoothstep(-0.28, 0.09, ray.z)
                    * saturate(-dot(normal, normalize(ray))) / (0.52 + dot(ray, ray));
        }
    }
    if (f.sky.z > 0.0) {
        for (uint i = 0; i < uint(f.pass.w); ++i) {
            float3 v = lamps[i].spill.xyz - world;
            float d2 = dot(v, v);
            float reach = saturate(1.0 - d2 / lamps[i].spill.w);
            float amount = reach * reach * lamps[i].lamp.w * saturate(dot(n, normalize(v))) / (1.0 + d2);
            light += float3(1, 0.625, 0.32) * f.sky.z * amount;
        }
    }
    return light;
}

struct Irradiance {
    float3 diffuse;
    float3 direct;
};

inline Irradiance illuminate(constant NGFrame &f, LightMaps maps, constant NGLamp *lamps,
                            float3 p, float3 normal, float3 baked) {
    float3 sky = mix(f.bounce.rgb, f.skylight.rgb, normal.y * 0.5 + 0.5);
    float3 ambient = sky * (0.14 + 0.86 * baked.g) + f.sunlight.rgb * (0.20 * baked.b);
    float3 sun = f.sunlight.rgb * shadow(f, maps, p, normal, baked);
    float3 lit = sun * saturate(dot(normal, f.light.xyz));
    return {ambient + lit + artificialLight(f, lamps, p, normal), sun};
}

inline float3 environment(constant NGFrame &f, texturecube<float> street, float3 direction, float lod) {
    if (f.pass.z > 0.5) return mix(f.bounce.rgb, f.haze.rgb, saturate(direction.y * 2.5 + 0.2));
    return street.sample(edgeSampler, direction, level(lod)).rgb;
}
