#include "Ground.h"
#include "Sky.h"
#include "Ambient.h"

struct Screen {
    float4 position [[position]];
    float2 coord;
};

vertex Screen screenVertex(uint id [[vertex_id]]) {
    float2 uv = float2((id << 1) & 2, id & 2);
    return {float4(uv * float2(2, -2) + float2(-1, 1), 0, 1), uv};
}

inline float3 viewRay(constant NGFrame &f, float2 uv) {
    float4 p = f.inverseProjection * float4(uv * float2(2, -2) + float2(-1, 1), 0.5, 1);
    return normalize(p.xyz / p.w - f.eye.xyz);
}

fragment half4 skyFragment(Screen in [[stage_in]], constant NGFrame &f [[buffer(0)]],
                           texture2d<float> sky [[texture(5)]]) {
    return half4(half3(atmosphere(f, viewRay(f, in.coord), sky)), 1);
}

vertex Pixel meshVertex(uint id [[vertex_id]], uint instance [[instance_id]],
                        device const Vertex *vertices [[buffer(0)]],
                        device const NGInstance *instances [[buffer(1)]],
                        constant NGFrame &f [[buffer(2)]]) {
    Vertex v = vertices[id];
    NGInstance item = instances[instance];
    float4 world = item.transform * float4(float3(v.position), 1);
    float3 x = item.transform[0].xyz, y = item.transform[1].xyz, z = item.transform[2].xyz;
    // The columns are orthogonal. Divide by squared length to handle
    // nonuniformly scaled branches without inverting a matrix per vertex.
    float3 n = float3(v.normal.xyz) / max(float3(0.0000001), float3(dot(x, x), dot(y, y), dot(z, z)));
    n = normalize(x * n.x + y * n.y + z * n.z + float3(0, 1e-7, 0));
    half3 color = half3(v.tint.xyz) / 127.0h;
    return {f.projection * world, world.xyz, n, half4(color * color * half3(item.tint.xyz), 1),
            float2(v.uv), float2(v.patch) / 65535.0, fract(float(id / 4) * 0.618034)};
}

struct Silhouette {
    float4 position [[position]];
    float2 uv;
};

vertex Silhouette shadowVertex(uint id [[vertex_id]], uint instance [[instance_id]],
                               device const Vertex *vertices [[buffer(0)]],
                               device const NGInstance *instances [[buffer(1)]],
                               constant NGFrame &f [[buffer(2)]]) {
    Vertex v = vertices[id];
    return {f.projection * (instances[instance].transform * float4(float3(v.position), 1)), float2(v.uv)};
}

fragment void shadowCutout(Silhouette in [[stage_in]], constant NGMaterial &m [[buffer(1)]],
                           texture2d<float> diffuse [[texture(0)]]) {
    if (diffuse.sample(repeatSampler, in.uv).a < m.finish.z) discard_fragment();
}

inline float elevationAt(int2 p, device const short *heights, device const uchar *skyline) {
    if (any(abs(p) > 1792)) {
        int2 cell = clamp(int2(floor(float2(p) / 12.0 + 288.0)), int2(0), int2(575));
        return 84 + float(skyline[cell.y * 576 + cell.x]) * 0.1;
    }
    return 90.0 + float(heights[(p.y + 1792) * 3585 + p.x + 1792]) * 0.01;
}

vertex Pixel groundVertex(uint id [[vertex_id]], device const int2 *grid [[buffer(0)]],
                          constant NGFrame &f [[buffer(2)]], device const short *heights [[buffer(3)]],
                          device const uchar *skyline [[buffer(4)]]) {
    int2 p = int2(f.patch.zw) + grid[id];
    float3 pos = float3(float(p.x), elevationAt(p, heights, skyline), float(p.y));
    float dx = elevationAt(p - int2(1,0), heights, skyline) - elevationAt(p + int2(1,0), heights, skyline);
    float dz = elevationAt(p - int2(0,1), heights, skyline) - elevationAt(p + int2(0,1), heights, skyline);
    return {f.projection * float4(pos, 1), pos, normalize(float3(dx, 2, dz)), half4(1), float2(0), float2(0), 0};
}

inline float3 film(constant NGFrame &f, Pixel in, RoadFinish road, texture2d<float> mirror, float3 eye) {
    if (f.weather.x <= 0 || road.sheen <= 0.005 || f.pass.y > 0 || f.pass.z > 0) return 0;
    float3 plane = float3(in.world.x, f.focus.y, in.world.z);
    float4 clip = f.roadMirror * float4(plane, 1);
    float2 uv = screenUV(clip);
    float grazing = pow(saturate(1.0 - abs(eye.y)), 3.22);
    float jitter = fract(52.982 * fract(dot(in.position.xy, float2(0.06711, 0.00584)))) - 0.5;
    float blur = 0.0036 + 0.025 * (1.0 - road.pool);
    uv += (road.ripples * 1.2 + float2(0.0, jitter * 0.29)) * float2(0.017, blur * 3.0);
    if (f.weather.z > 0) {
        float2 cell = plane.xz * 3.6;
        float id = fract(dot(floor(cell), float2(0.173, 0.739)));
        float2 drop = fract(cell) - 0.5;
        float t = fract(f.eye.w * 1.5 + id * 177.0);
        float ring = length(drop) - 0.48 * t;
        uv += 0.09 * drop * exp(-ring * ring * 840.0) * (1.0 - t) * road.pool;
    }
    float lod = mix(2.16, 0.16, road.pool);
    float3 streak = 0;
    for (int i = -3; i <= 3; i++) {
        float t = float(i) / 3.0;
        float2 point = uv + float2(t * jitter * 0.00094, t * (blur + 0.016));
        float3 shine = mirror.sample(edgeSampler, point, level(lod)).rgb;
        streak += min(shine, float3(6.0)) * (1.0 - 0.63 * abs(t)) * 0.22;
    }
    float coating = f.weather.x * saturate(road.sheen) * (0.22 + 0.89 * road.pool);
    float rim = 1.0 - smoothstep(0.46, 0.565, abs(uv.y - 0.5));
    return coating * (streak * (0.147 + 0.74 * grazing) * (1.0 - road.lanePaint * 0.55) * rim
                     + 0.039 * float3(0.55, 0.75, 1.0) * grazing);
}

fragment half4 groundFragment(Pixel in [[stage_in]], constant NGFrame &f [[buffer(0)]],
                              constant NGMaterial &m [[buffer(1)]], constant NGLamp *lamps [[buffer(2)]],
                              depth2d<float> inner [[texture(3)]], depth2d<float> outer [[texture(4)]],
                              texture2d<float> road [[texture(7)]],
                              texture2d<float> region [[texture(9)]], texture2d<float> fields [[texture(10)]],
                              texture2d<ushort, access::read> lanes [[texture(11)]],
                              texture2d<float, access::read> records [[texture(12)]],
                              texture2d<float> patches [[texture(13)]], texture2d<float> relief [[texture(14)]],
                              texture2d<float> wear [[texture(15)]], texture2d<float> gravel [[texture(16)]],
                              texture2d<float> lawn [[texture(17)]], texture2d<float> normal [[texture(18)]],
                              texture2d<float> light [[texture(19)]], texture2d<float> yards [[texture(20)]],
                              texture2d_array<float> mask [[texture(21)]]) {
    if (f.pass.y > 0 && in.world.y < f.pass.x) discard_fragment();
    GroundMaps maps = {region, fields, lanes, records, patches, relief, wear, gravel, lawn, normal, light, yards, mask};
    RoadFinish material = roadMaterial(in.world.xz, maps, f, m.kind == NG_DECK);
    float3 baked = light.sample(edgeSampler, in.world.xz / 3584.0 + 0.5).rgb;
    float3 n = normalize(in.normal + material.surfaceRelief);
    float3 eye = normalize(f.eye.xyz - in.world);
    Irradiance sun = illuminate(f, {inner, outer}, lamps, in.world, n, baked);
    float gloss = pow(saturate(dot(n, normalize(eye + f.light.xyz))), 21.0);
    float grazing = pow(1 - saturate(dot(eye, n)), 3.0);
    float3 glint = 0.29 * sun.direct * gloss + float3(0.019, 0.028, 0.046) * grazing;
    float3 color = material.color * (sun.diffuse + material.sheen * glint);
    color += film(f, in, material, road, eye);
    return half4(half3(air(f, in.world, color)), 1);
}

inline float3 perturb(Pixel in, float3 normal, texture2d<float> bump) {
    float3 map = bump.sample(tileSampler, in.uv).rgb * 2.0 - 1.0;
    float3 q0 = dfdx(in.world), q1 = dfdy(in.world);
    float2 st0 = dfdx(in.uv), st1 = dfdy(in.uv);
    float3 q1perp = cross(q1, normal), q0perp = cross(normal, q0);
    float3 tangent = q1perp * st0.x + q0perp * st1.x;
    float3 bitangent = q1perp * st0.y + q0perp * st1.y;
    float scale = rsqrt(max(1e-16, max(dot(tangent, tangent), dot(bitangent, bitangent))));
    return normalize(normal * max(0.26, map.z) + (tangent * map.x - bitangent * map.y) * scale * 0.74);
}

inline float3 paint(constant NGFrame &f, constant NGMaterial &m, texturecube<float> street,
                    Irradiance lit, float3 diffuse, float3 eye, float3 normal) {
    float rough = max(m.finish.x, 0.065);
    float metal = m.finish.y;
    float3 halfVector = normalize(eye + f.light.xyz);
    float nl = saturate(dot(normal, f.light.xyz)), nv = saturate(dot(normal, eye));
    float nh = saturate(dot(halfVector, normal)), vh = saturate(dot(eye, halfVector));
    float3 f0 = mix(float3(0.043), diffuse, metal);
    float3 fresnel = f0 + (1.0 - f0) * pow(1.0 - vh, 5.0);
    float a2 = pow(rough, 4.0);
    float spread = nh * nh * (a2 - 1.0) + 1.0;
    float distribution = a2 / max(1e-6, spread * spread);
    float k = (rough + 1.0) * (rough + 1.0) * 0.125;
    float mask = 0.25 / (mix(nv, 1.0, k) * mix(nl, 1.0, k));
    float3 spec = distribution * mask * fresnel * nl * lit.direct;
    float3 reflected = reflect(-eye, normal);
    float3 scene = environment(f, street, reflected, 5.4 * rough);
    float3 edge = mix(f0, max(float3(1.0 - rough), f0), pow(1.0 - nv, 5.0));
    float3 base = lit.diffuse * diffuse * (1.0 - metal);
    float3 result = base + spec + scene * edge * (1.0 - 0.42 * rough);
    if (m.kind == NG_PAINT) {
        // The clear top coat keeps a sharper image of the street than
        // the metallic base. Preserve the ivory band under both layers.
        float3 coat = environment(f, street, reflected, 0.54);
        float gloss = 0.031 + 0.33 * pow(1.0 - nv, 4.0);
        result += gloss * coat + 0.3 * diffuse * pow(saturate(reflected.y), 2.0) * f.skylight.rgb;
        result += 3.8 * pow(nh, 1080.0) * lit.direct;
    }
    return result;
}

inline float3 glass(constant NGFrame &f, Pixel in, float3 eye, float3 normal,
                    texturecube<float> street, float3 color, float pane) {
    float facing = clamp(dot(eye, normal), 0.06, 1.0);
    float3 reflected = environment(f, street, reflect(-eye, normal), 1.28);
    float2 uv = saturate(float2(in.uv.x, 1.0 - in.uv.y));
    float2 ray = -float2(dot(eye, cross(float3(0, 1, 0), normal)), eye.y) / facing;
    float2 boundary = mix(uv, 1.0 - uv, step(float2(0), ray)) / max(abs(ray), float2(0.0001));
    float depth = min(0.53, min(boundary.x, boundary.y));
    float2 inside = uv + depth * ray;
    // Subpixel slats should converge on the average light in the room.
    // A sharp repeating edge aliases as the camera passes a distant house.
    float slat = inside.y * 17.0;
    float contrast = 1.0 - smoothstep(0.21, 0.55, fwidth(slat));
    float blinds = 0.77 - 0.15 * sin(6.2831853 * slat) * contrast;
    float curtain = smoothstep(0.07, 0.28, min(inside.x, 1.0 - inside.x));
    float lamp = f.sky.z * smoothstep(0.44, 0.53, in.room);
    float3 room = mix(float3(0.024, 0.026, 0.029), float3(1.86, 0.895, 0.354), lamp);
    room *= (0.44 + curtain * 0.62) * mix(1.0, blinds, step(in.room, 0.76));
    return mix(color, mix(room, reflected, 0.18 + 0.64 * pow(1.0 - facing, 4.0)), pane);
}

inline float3 creek(constant NGFrame &f, Pixel in, float3 eye, texture2d<float> mirror,
                    texturecube<float> street, texture2d<float> noise, Irradiance lit) {
    float t = f.eye.w * 0.025;
    float2 p = in.world.xz;
    float3 a = noise.sample(repeatSampler, p / 4.67 + float2(t, -t)).rgb;
    float3 b = noise.sample(repeatSampler, p / 2.98 + float2(-t * 1.35, t * 0.74)).rgb;
    float2 wave = a.xy + b.yx - 1.0;
    if (f.season.z > 0.5) {
        float drift = noise.sample(repeatSampler, p * 0.086).b;
        return lit.diffuse * mix(float3(0.28, 0.42, 0.51), float3(0.855, 0.911, 1), smoothstep(0.21, 0.65, drift));
    }
    float4 clip = f.creekMirror * float4(in.world, 1);
    float2 uv = screenUV(clip) + wave * float2(0.025, 0.097);
    float3 normal = normalize(float3(wave.x * 0.29, 1, wave.y * 0.29));
    float3 reflection = environment(f, street, reflect(-eye, normal), 1.7);
    if (f.pass.z == 0 && clip.w > 0) {
        float edge = max(abs(uv.x - 0.5), abs(uv.y - 0.5));
        reflection = mix(mirror.sample(edgeSampler, uv, level(0.54)).rgb, reflection, smoothstep(0.42, 0.5, edge));
    }
    float3 silt = float3(0.048, 0.081, 0.064) * lit.diffuse;
    float glint = pow(saturate(dot(normal, normalize(eye + f.light.xyz))), 520.0);
    return mix(silt, reflection, 0.22 + 0.74 * pow(1.0 - saturate(dot(normal, eye)), 2.85)) + glint * lit.direct;
}

// Orbiting beside a spruce can put the camera inside its crown. Clear the
// line to the cabin in the driver's view. Keep the tree in mirrors and shadows.
inline bool blocksDriver(constant NGFrame &f, float3 world) {
    if (f.pass.y > 0 || f.pass.z > 0) return false;
    float3 cabin = f.focus.xyz + float3(0, 0.61, 0);
    float target = (f.projection * float4(cabin, 1)).w;
    float depth = (f.projection * float4(world, 1)).w;
    if (depth >= target - 0.54) return false;
    float3 gap = (world - f.eye.xyz) - (cabin - f.eye.xyz) * (depth / target);
    return dot(gap, gap) < 5.76;
}

// The train's wider orbit can start inside a crown. On a single-sample
// simulator, discarding these overlapping cutouts leaves black tiles in
// the sky and on the road. A zero sample mask preserves both underneath.
struct MeshPixel {
    half4 color [[color(0)]];
    uint coverage [[sample_mask]];
};

fragment MeshPixel meshFragment(Pixel in [[stage_in]], constant NGFrame &f [[buffer(0)]],
                            constant NGMaterial &m [[buffer(1)]], constant NGLamp *lamps [[buffer(2)]],
                            texture2d<float> diffuse [[texture(0)]], texture2d<float> bump [[texture(1)]],
                            texture2d<float> atlas [[texture(2)]], depth2d<float> inner [[texture(3)]],
                            depth2d<float> outer [[texture(4)]], texturecube<float> street [[texture(6)]],
                            texture2d<float> water [[texture(8)]], texture2d<float> noise [[texture(14)]]) {
    if (f.pass.y > 0 && in.world.y < f.pass.x) return {half4(0), 0u};
    float4 texel = m.finish.w > 0 ? diffuse.sample(tileSampler, in.uv) : diffuse.sample(edgeSampler, in.uv);
    if (texel.a < m.finish.z) return {half4(0), 0u};
    float3 albedo = m.color.rgb * float3(in.tint.rgb) * texel.rgb;
    float3 eye = normalize(f.eye.xyz - in.world);
    float3 n = normalize(in.normal);
    if ((m.kind == NG_LENS || m.kind == NG_SIGN) && dot(n, eye) <= 0.0) return {half4(0), 0u};
    if (m.kind == NG_LENS && texel.a < 0.34) return {half4(0), 0u};
    bool tree = m.kind == NG_MAPLE || m.kind == NG_SPRUCE;
    if ((tree || m.kind == NG_TRUNK) && blocksDriver(f, in.world)) return {half4(0), 0u};
    if (tree || m.kind == NG_GRASS) {
        if (m.kind == NG_MAPLE) {
            if (f.season.y > 0) {
                float hue = 0.5 + 0.5 * sin(0.42 * in.world.x + 0.23 * in.world.z + in.world.y * 0.21);
                albedo *= mix(float3(8.53, 0.57, 0.26), float3(5.64, 1.68, 0.38), hue);
            }
            if (f.season.x > 0) albedo *= float3(2.06, 1.35, 0.92);
        }
        n = normalize(float3(0, 1, 0) + n * (tree ? 0.81 : 0.19));
    } else if (dot(n, eye) < 0) {
        n = -n;
    }
    if (m.hasNormal != 0) n = perturb(in, n, bump);
    float3 baked = float3(1, 1, 0);
    if (in.patch.x > 0) baked = atlas.sample(linearSampler, in.patch).rgb;
    if (f.season.z > 0 && m.isCar == 0 && m.kind != NG_WINDOW && m.kind != NG_WATER) {
        float coverage = smoothstep(0.48, 0.95, n.y + (noise.sample(repeatSampler, in.world.xz / 3.0).b - 0.45));
        albedo = mix(albedo, float3(0.784, 0.87, 0.953), coverage);
    }
    if (m.kind == NG_SNOW) {
        float3 grain = noise.sample(repeatSampler, in.world.xz * 1.7).rgb;
        albedo = float3(0.76, 0.824, 0.92) * (0.89 + (grain.b - 0.45) * 0.52);
    }
    Irradiance light = illuminate(f, {inner, outer}, lamps, in.world, n, baked);
    float3 color = light.diffuse * albedo;
    float opacity = m.finish.z > 0 ? smoothstep(m.finish.z - 0.06, m.finish.z + 0.3, texel.a) : m.color.a;
    if (m.isCar != 0) {
        color = paint(f, m, street, light, albedo, eye, n);
        if (m.kind == NG_BEAM) color += f.motion.x * float3(9.74, 8.39, 6.85);
        if (m.kind == NG_BRAKE) color += float3(1, 0.006, 0.001) * (0.18 + 1.28 * f.motion.y + 6.5 * f.motion.z);
        if (m.kind == NG_TAIL) color += float3(1, 0.008, 0.002) * (0.82 + 2.3 * f.motion.z);
        if (m.kind == NG_ILLUMINATED) color += 0.88 * albedo;
        if (m.kind == NG_INTERIOR) color += 0.66 * albedo;
        if (m.kind == NG_GLOBE) color += f.motion.x * float3(3.0, 1.85, 0.72);
        if (m.kind == NG_LAMPLIT) color += f.motion.x * float3(0.33, 0.21, 0.1) * albedo;
        if (m.kind == NG_DIAL) color += albedo * f.motion.y * 1.6;
        if (m.kind == NG_GLASS) {
            float edge = pow(1.0 - saturate(dot(n, eye)), 3.0);
            color = mix(albedo * light.diffuse, environment(f, street, reflect(-eye, n), 0.75), 0.46 + edge * 0.45);
            opacity += 0.39 * edge;
        }
    } else if (m.kind == NG_WINDOW) {
        color = glass(f, in, eye, n, street, color, 1.0 - smoothstep(0.051, 0.19, texel.g));
    } else if (m.kind == NG_LENS || m.kind == NG_SIGN) {
        color = albedo * texel.a * (1.16 + f.sky.z * (m.kind == NG_LENS ? 5.3 : 0.5));
    } else if (m.kind == NG_WATER) {
        color = creek(f, in, eye, water, street, noise, light);
    } else if (tree) {
        color += albedo * light.direct * (0.16 + 0.35 * pow(saturate(dot(-eye, f.light.xyz)), 3.0));
    }
    return {half4(half3(air(f, in.world, color)), half(opacity)), ~0u};
}

struct Crown {
    float4 position [[position]];
    float3 world;
    float2 coord;
    float3 shade;
};

constant float2 corners[] = {float2(0,0), float2(1,0), float2(0,1), float2(0,1), float2(1,0), float2(1,1)};

vertex Crown woodlandVertex(uint id [[vertex_id]], uint instance [[instance_id]],
                            device const float4 *sites [[buffer(0)]], device const float4 *shapes [[buffer(1)]],
                            constant NGFrame &f [[buffer(2)]]) {
    float4 site = sites[instance], shape = shapes[instance];
    float2 uv = corners[id];
    float2 delta = f.eye.xz - site.xz;
    float radius = max(0.01, length(delta));
    float2 eye = delta / radius;
    float2 right = float2(eye.y, -eye.x);
    float3 p = site.xyz;
    p.xz += right * (uv.x - 0.5) * shape.x * 1.26;
    p.y += site.w * (0.5 + (uv.y - 0.5) * 1.26);
    float4 clip = f.projection * float4(p, 1);
    float3 shade = float3(smoothstep(shape.w - 35.0, shape.w, radius), shape.z,
                          smoothstep(-0.72, 0.72, dot(eye, f.sun.xz)));
    if (shade.x == 0 || radius > 1800) clip = float4(2, 0, 0, 1);
    float u = dot(right, f.sun.xz) > 0 ? 1.0 - uv.x : uv.x;
    return {clip, p, float2((u + shape.y) * 0.125, 1.0 - uv.y * 0.5), shade};
}

fragment half4 woodlandFragment(Crown in [[stage_in]], constant NGFrame &f [[buffer(0)]],
                                texture2d<float> atlas [[texture(0)]]) {
    float4 c = mix(atlas.sample(edgeSampler, in.coord), atlas.sample(edgeSampler, in.coord - float2(0,0.5)), in.shade.z);
    if (in.coord.x < 0.625) {
        if (f.season.z > 0) {
            c.rgb = c.rgb * float3(0.73, 0.41, 0.52) + 0.04;
            c.a *= 0.42;
        } else if (f.season.y > 0) {
            c.rgb *= mix(float3(6.5, 0.63, 0.33), float3(4.89, 1.57, 0.48), in.shade.y);
        } else if (f.season.x > 0) c.rgb *= float3(2.25, 1.42, 0.97);
    } else if (f.season.z > 0) c.rgb += 0.18 * c.a;
    if (c.a * in.shade.x < 0.27) discard_fragment();
    float3 light = mix(float3(1), float3(0.53, 0.35, 0.28), f.sky.x);
    light = mix(light, float3(0.042, 0.062, 0.12), f.sky.y);
    return half4(half3(air(f, in.world, light * c.rgb * in.shade.y)), 1);
}

// Hold headlamp and chrome highlights in linear HDR until the final pass.
fragment half4 displayFragment(Screen in [[stage_in]], constant NGFrame &f [[buffer(0)]],
                               texture2d<float> image [[texture(0)]], depth2d<float> depth [[texture(1)]]) {
    float2 uv = in.coord;
    float2 p = uv * 2.0 - 1.0;
    float2 pixel = 1.0 / float2(image.get_width(), image.get_height());
    float3 light = image.sample(linearSampler, uv).rgb * contactShade(f, depth, uv, pixel);
    float3 bloom = max(image.sample(edgeSampler, uv, level(3)).rgb - 0.55, float3(0));
    float3 halo = max(image.sample(edgeSampler, uv, level(5)).rgb - 0.48, float3(0));
    light += bloom * (0.072 + 0.045 * f.sky.x) + halo * (0.078 + 0.042 * f.sky.x);
    light *= 1.31 * (1.0 - 0.066 * dot(p, p));
    float y = dot(light, float3(0.2126, 0.7152, 0.0722));
    float3 c = mix(light, float3(y), 0.016);
    c *= mix(float3(0.97, 1.0, 1.04), float3(1.042, 1.0, 0.946), smoothstep(0.03, 0.58, y));
    c *= (y + 0.034) / (y + 0.109);
    c += float3(0.0007, 0.0009, 0.0015);
    float peak = max(c.r, max(c.g, c.b));
    if (peak > 0.68) {
        float compressed = 1.0 - 0.1024 / (peak - 0.36);
        c = mix(c * (compressed / peak), float3(compressed), 1.0 - 1.0 / (1.0 + 0.27 * (peak - compressed)));
    }
    float noise = fract(52.982 * fract(dot(in.position.xy, float2(0.06711, 0.00584))));
    return half4(half3(c + (noise - 0.5) / 530.0), 1);
}

#include "Plants.h"
#include "Weather.h"
