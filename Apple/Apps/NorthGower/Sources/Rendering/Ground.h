#pragma once
#include "Light.h"

struct GroundMaps {
    texture2d<float> regionMap;
    texture2d<float> fields;
    texture2d<ushort, access::read> laneIndex;
    texture2d<float, access::read> laneGeometry;
    texture2d<float> patches;
    texture2d<float> relief;
    texture2d<float> wear;
    texture2d<float> gravel;
    texture2d<float> lawn;
    texture2d<float> roadDetail;
    texture2d<float> daylight;
    texture2d<float> yards;
    texture2d_array<float> localMap;
};

struct RoadFinish {
    float3 color;
    float3 surfaceRelief;
    float2 ripples;
    float sheen;
    float pool;
    float lanePaint;
};

struct Lane {
    float2 lines;
    float tracks;
    float edge;
    float ballast;
    float wearRate;
};

// On either side of a joint use the bisector to choose the closer
// section. Each inverse turn returns that section to straight coordinates.
inline float2 unfold(float2 p, float pivot, float2 turn) {
    float2 q = p - float2(0, pivot);
    if (q.x * turn.x + q.y * (1.0 + turn.y) <= 0.0) return p;
    return float2x2(turn.y, turn.x, -turn.x, turn.y) * q + float2(0, pivot);
}

inline float2 vehicleDistance(float2 local, constant NGJoints &joints) {
    if (joints.pivots.x == 0.0) return abs(local);
    float4 turns = local.y < 0.0 ? joints.front : joints.rear;
    float2 link = unfold(float2(local.x, abs(local.y)), joints.pivots.x, turns.xy);
    return abs(unfold(link, joints.pivots.y, turns.zw));
}

// Apply contact darkening directly to the sloping surface. A flat
// transparent quad intersects the road crown or clips at a ditch.
inline float contact(float2 p, constant NGFrame &f) {
    float4 wheels = f.tyres;
    float axle = f.focus.w;
    float2 local = (f.inverseCar * float4(p.x, f.focus.y, p.y, 1.0)).xz;
    float2 d = vehicleDistance(local, f.joints);
    float gap = length(max(d - (f.hull.xy - float2(0.31, 0.5)), float2(0.0)));
    float under = 0.86 * (1.0 - smoothstep(0.0, 0.77, gap));
    float2 wheel = local.y < 0.0 ? wheels.xy : wheels.zw;
    float2 tyre = (d - float2(wheel.x, axle)) * float2(1.0 / (wheel.y + 0.091), 3.5);
    return 1.0 - max(1.0 - smoothstep(0.35, 1.65, length(tyre)), under);
}

inline float2 toLine(float2 p, float2 a, float2 b, bool ray) {
    float2 axis = b - a;
    float t = max(0.0, dot(p - a, axis) / max(0.00001, dot(axis, axis)));
    return p - (a + (ray ? t : min(1.0, t)) * axis);
}

inline float stripe(float d, float width, float pixel) {
    float start = max(-0.5 * pixel, d - width * 0.5);
    float end = min(0.5 * pixel, d + width * 0.5);
    return max(0.0, end - start) / pixel;
}

// Average the painted part of a cycle once several dashes fit
// in a pixel. This keeps the horizon stable as the car moves.
inline float stroke(float s, float phase, float cycle, float lengthOn, float pixel) {
    if (lengthOn <= 0.0) return 0.0;
    if (lengthOn >= cycle) return 1.0;
    float d = positiveMod(s - phase + 0.5 * (cycle - lengthOn), cycle) - 0.5 * cycle;
    return mix(stripe(d, lengthOn, pixel), lengthOn / cycle, smoothstep(0.36, 1.0, pixel / cycle));
}

// Each pair of texels gives the endpoints, widths at both ends,
// colour channel and cell population. Integrate over the pixel in
// the stroke's own directions, including the ends of a stop bar.
inline int2 paintAddress(int index, int paintRow, int columns) {
    columns /= 2;
    return int2((index % columns) * 2, paintRow + index / columns);
}

inline float3 roadPaint(float2 p, int first, int paintRow, texture2d<float, access::read> laneGeometry) {
    float2 dx = dfdx(p), dz = dfdy(p);
    float3 coats = float3(0.0);
    if (first == 0) return coats;
    int end = first + int(laneGeometry.read(uint2(paintAddress(first, paintRow, int(laneGeometry.get_width())) + int2(1, 0))).w);
    for (int i = first; i < end; ++i) {
        int2 address = paintAddress(i, paintRow, int(laneGeometry.get_width()));
        float4 ends = laneGeometry.read(uint2(address));
        float3 style = laneGeometry.read(uint2(address + int2(1, 0))).xyz;
        float span = length(ends.zw - ends.xy);
        float2 u = (ends.zw - ends.xy) / span;
        float2x2 axes = float2x2(float2(u.x, -u.y), float2(u.y, u.x));
        float2 d = axes * (p - ends.xy);
        float2 pixel = max(float2(0.012), abs(axes * dx) + abs(axes * dz));
        float width = mix(style.x, style.y, clamp(d.x / span, 0.0, 1.0));
        float layer = stripe(d.y, width, pixel.y) * stripe(d.x - 0.5 * span, span, pixel.x);
        int channel = int(style.z);
        coats[channel] = max(coats[channel], layer);
    }
    return coats;
}

inline float wornEdge(float gap) {
    return smoothstep(-0.99, 0.065, gap) * (1.0 - smoothstep(0.1, 0.6, gap));
}

inline Lane markings(float2 p, float2 offset, int id, texture2d<float, access::read> laneGeometry) {
    float2 dx = dfdx(p), dz = dfdy(p);
    if (id == 0) return Lane{float2(0.0), 0.0, 0.0, 0.0, 0.53};
    float4 ab = laneGeometry.read(uint2(int2(id, 0)));
    float4 ends = laneGeometry.read(uint2(int2(id, 1)));
    float4 road = laneGeometry.read(uint2(int2(id, 2)));
    float halfWidth = road.x;
    float2 gap = toLine(p, ab.xy, ab.zw, false);
    // Some surveyed chords are shorter than a lookup cell. Extend
    // the adjoining tangents so the paint reaches the cell boundary.
    float2 before = toLine(p, ab.xy, ends.xy, true);
    float2 after = toLine(p, ab.zw, ends.zw, true);
    if (dot(before, before) < dot(gap, gap)) gap = before;
    if (dot(after, after) < dot(gap, gap)) gap = after;
    float across = max(0.0, length(gap) + (offset.x + offset.y) * 0.041);
    if (road.w <= 0.0) {
        float lane = min(1.88, 0.5 * (halfWidth - 0.24));
        float tread = abs(across - lane + 0.42 * offset.y) - 0.795;
        // Tyre paths spread across a turnaround. The measured centre
        // may lie several metres beyond the street's last survey point.
        float radius = -road.w;
        float straight = radius > 0.0 ? smoothstep(radius * 0.49, radius + 5.5, distance(p, road.yz)) : 1.0;
        return Lane{float2(0.0), straight * 0.48 * exp(-tread * tread * 7.9),
            straight * wornEdge(across - halfWidth), 0.0, 0.48};
    }
    float2 tangent = normalize(ab.zw - ab.xy);
    float2 side = float2(-tangent.y, tangent.x);
    float pixel = max(0.014, abs(dot(side, dx)) + abs(dot(side, dz)));
    float along = max(0.014, abs(dot(tangent, dx)) + abs(dot(tangent, dz)));
    float s = clamp(road.z + dot(p - ab.xy, tangent), 0.0, float(laneGeometry.get_width() - 2));
    int row = int(road.w);
    int m = int(s + 0.5);
    float4 run = laneGeometry.read(uint2(int2(m, row)));
    // Interpolate positions to keep the sides of the taper smooth.
    // Use the closest record for visibility and dash phase.
    int2 col = int2(int(s), row + 1);
    float4 marks = mix(laneGeometry.read(uint2(col)),
                     laneGeometry.read(uint2(col + int2(1, 0))), fract(s));
    float4 edge = laneGeometry.read(uint2(int2(m, row + 2)));
    float lateral = dot(gap, side) < 0.0 ? -across : across;
    float centre = stripe(lateral - marks.x, 0.125, pixel) * stroke(s, run.x, run.y, run.z, along)
                 + stripe(lateral - marks.y, 0.125, pixel) * stroke(s, run.x, run.y, run.w, along);
    float white = stripe(lateral - marks.z, 0.13, pixel) * edge.x
                + stripe(lateral - marks.w, 0.13, pixel) * edge.y;
    if (edge.w != 0.0) {
        float2 a = laneGeometry.read(uint2(col + int2(0, 1))).zw;
        float2 b = laneGeometry.read(uint2(col + int2(1, 1))).zw;
        float divider = a.y * b.y == 0.0 ? edge.z : mix(a.x, b.x, fract(s));
        float dash = edge.w < 0.0 ? 1.0 : stroke(s, edge.w, 6.1, 3.2, along);
        white = max(white, stripe(lateral - divider, 0.14, pixel) * dash);
    }
    if (marks.y - marks.x > 0.43 && lateral > marks.x && lateral < marks.y) {
        float hatch = positiveMod(s - 0.55 * (lateral - marks.x) - 1201.0 + 2.5, 5.0) - 2.5;
        centre = max(centre, stripe(hatch, 0.146, along + 0.55 * pixel));
    }
    // Follow the traffic through a widening, even where the yellow
    // line disappears at a junction or divides around an island.
    int2 path = col + int2(0, 2);
    float4 tracks = mix(laneGeometry.read(uint2(path)),
                      laneGeometry.read(uint2(path + int2(1, 0))), fract(s));
    float3 tyre = abs(lateral - tracks.xyz + 0.42 * offset.y) - 0.795;
    float3 polish = exp(-tyre * tyre * 7.9);
    float track = max(max(polish.x, polish.y), polish.z * tracks.w);
    float2 limits = mix(float2(halfWidth), float2(-marks.z, marks.w) + 0.394, edge.xy);
    float margin = wornEdge(max(-lateral - limits.x, lateral - limits.y));
    return Lane{float2(centre, white), track, margin, road.y, 0.85 - 0.61 * road.y};
}

inline RoadFinish roadMaterial(float2 p, GroundMaps maps, constant NGFrame &f, bool deck) {
    const float regionSpan = 3584.0;
    bool spring = f.season.x > 0.5, autumn = f.season.y > 0.5, winter = f.season.z > 0.5;
    float wetness = f.weather.x;
    float3 surfaceRelief = 0;
    float sheen = 0, pool = 0, lanePaint = 0;
    float2 ripples = 0;
    float2 twist = float2x2(float2(0.8, -0.6), float2(0.6, 0.8)) * p;
    // Red and green carry the gravel normal, blue holds the brightness
    // of the same stone. Remap it around the mean for mixing with dirt.
    float3 rocks = maps.gravel.sample(tileSampler, p / 3.46).rgb;
    float stone = max(0.0, 0.235 + (rocks.b - 0.49) * 0.84);
    float chips = stone - 0.235;
    float stain = maps.patches.sample(tileSampler, p / 5.87).g - 0.224;
    float weather = maps.patches.sample(tileSampler, twist / 27.0).g - 0.224;
    float2 offset = float2(chips * 0.42 + stain, stain * 1.24 - weather);
    float2 tile = (p - f.patch.xy + offset) / 128.0;
    int2 cell = clamp(int2(floor(tile)), int2(0), int2(2));
    float2 coord = ((tile - float2(cell)) * 128.0 + 1.0) / 130.0;
    float4 detail = maps.localMap.sample(linearSampler, coord, uint(cell.y * 3 + cell.x));
    float4 distant = maps.regionMap.sample(linearSampler, p / regionSpan + 0.5);
    float2 distanceToGT = abs(p - f.focus.xz);
    float4 mask = deck ? float4(1, 1, 0, 1) : mix(detail, distant, smoothstep(82.0, 126.0, max(distanceToGT.x, distanceToGT.y)));
    float4 lot = maps.yards.sample(linearSampler, (p + offset * 2.1) / 3584.0 + 0.5);
    float2 sod = p / 3.59;
    float3 grass = maps.lawn.sample(tileSampler, sod).rgb;
    float2 bladesNormal = wetness > 0.0 ? (rocks.rg - 0.5) * 0.49 : maps.roadDetail.sample(tileSampler, sod).xy - 0.5;
    float3 field = maps.lawn.sample(tileSampler, twist / 53.0).rgb;
    // A high near-infrared response suggests vigorous grass. Keep
    // broad patches of drier sod among the healthier, cooler greens.
    float vigor = smoothstep(-0.015, 0.946, lot.r + weather + 0.82 * stain);
    float rough = smoothstep(0.38, 0.89, lot.b);
    float3 turf = mix(float3(0.94, 1.04, 0.74), float3(0.33, 0.86, 0.51), vigor);
    float3 blades = mix(grass, field, 0.23) * turf * (0.49 + field.g * 4.19);
    blades *= 0.94 + 0.37 * lot.b - 0.31 * rough;
    float earth = smoothstep(0.22, 0.74, lot.g + chips * 0.69 + weather * 0.87);
    float3 surface = float3(0.95, 0.92, 0.84) * (stone * 0.52 + weather * 0.32 + 0.048);
    blades = mix(blades, surface, earth);
    float4 sampleField = maps.fields.sample(linearSampler, (p + 1.6 * offset) / regionSpan + 0.5);
    float3 country = sampleField.rgb;
    // The channels encode crop, drainage and degrees clockwise from east.
    float crop = country.r * 255.0;
    float angle = country.b * 4.45058959;
    float row = dot(p, float2(-sin(angle), cos(angle)));
    float spacing = crop > 210.0 ? 0.78 : crop > 150.0 ? 0.66 : crop > 90.0 ? 0.25 : 3.5;
    float rowContrast = 1.0 - smoothstep(0.22, 0.75, fwidth(row) / spacing);
    float furrow = 1.0 - 0.21 * rowContrast * cos(row * 6.2831853 / spacing);
    float tramline = smoothstep(0.54, 0.93, cos(row * 0.54));
    float3 tint = crop > 210.0 ? float3(0.74, 0.78, 0.42) : crop > 150.0 ? float3(1.45, 1.32, 0.62)
        : crop > 90.0 ? float3(3.62, 2.18, 1.11) : float3(1.32, 1.54, 0.83);
    float3 plants = (grass * 0.41 + field * 0.59) * tint;
    // Keep the surveyed bearing of the rows through planting and harvest.
    if (autumn) {
        blades *= float3(1.42, 0.86, 0.69);
        float3 straw = crop > 210.0 ? float3(0.31, 0.192, 0.077) : crop > 150.0
            ? float3(0.217, 0.124, 0.051) : float3(0.42, 0.257, 0.094);
        float3 stubble = straw * max(0.26, 0.25 + 3.8 * field.g + 1.4 * grass.r + weather * 1.86);
        plants = mix(plants * float3(1.39, 0.77, 0.52), stubble, smoothstep(60.0, 100.0, crop));
        furrow *= 0.93 - 0.16 * tramline;
    } else if (spring) {
        blades *= float3(1.28, 1.21, 0.96);
        float3 soil = float3(0.153, 0.089, 0.046) * (0.52 + 4.8 * field.r + weather);
        float shoots = (1.0 - smoothstep(0.79, 0.991, furrow)) * 0.84;
        float3 seedbed = mix(soil, float3(0.127, 0.212, 0.038) * (0.71 + 2.8 * grass.g), shoots);
        plants = mix(plants, seedbed, smoothstep(60.0, 100.0, crop));
    }
    blades = mix(blades, plants * furrow * (1.0 - 0.13 * tramline), sampleField.a * smoothstep(5.0, 53.0, crop));
    float3 damp = blades * float3(0.31, 0.46, 0.42) + float3(0.008, 0.005, 0.002);
    blades = mix(blades, damp, clamp(sampleField.g * (1.23 + stain * 1.2), 0.0, 1.0));
    float jitter = chips * 0.59 + stain * 0.95;
    float paved = smoothstep(0.24, 0.75, mask.r + jitter * 0.38);
    float shoulder = smoothstep(0.08, 1.0, mask.b + mask.r + jitter * 1.85 + weather);
    shoulder *= smoothstep(0.0, 0.29, mask.r + mask.b);
    uint2 address = uint2(clamp(floor(p * 0.5) + 896.0, 0.0, 1791.0));
    int2 laneCell = int2(maps.laneIndex.read(address).rg);
    Lane lanes = markings(p, offset, laneCell.x, maps.laneGeometry);
    float3 verge = float3(1.08, 1.01, 0.85) * (stone * 0.64 + 0.029 + weather * 0.46);
    float3 ballast = float3(0.95, 0.96, 0.99) * (0.039 + 0.313 * stone + 0.13 * weather);
    float3 ground = mix(blades, mix(verge, ballast, lanes.ballast), shoulder);

    float2 texel = p / 4.86;
    float3 grit = maps.relief.sample(tileSampler, texel, bias(-0.52)).rgb;
    float2 grain = grit.rg - 0.5;
    float tar = mix(grit.b, maps.relief.sample(tileSampler, twist / 9.76, bias(-0.42)).b, 0.41);
    float aggregate = clamp((tar - 0.423) * 0.34, -0.045, 0.1);
    float2 soilNormal = mix(bladesNormal * 2.7, (rocks.rg - 0.5) * 1.56, max(shoulder, earth));
    float2 tilt = mix(soilNormal, grain * 2.12, paved);
    surfaceRelief = float3(tilt.x, 0.0, tilt.y);

    float3 localPaint = roadPaint(p, laneCell.y, int(f.season.w), maps.laneGeometry);
    float reach = 1.0 - smoothstep(110.0, 166.0, length(p - f.focus.xz));
    float2 lines = max(lanes.lines * (1.0 - localPaint.r), localPaint.bg);
    // Wheel paths polish the centre of a lane. Beside them, accumulated
    // dirt and crumbling asphalt give way to the granular shoulder.
    float track = lanes.tracks * reach;
    float margin = lanes.edge * reach;
    float worn = smoothstep(-0.053, 0.061, weather + 0.37 * stain);
    float3 damage = maps.wear.sample(tileSampler, p / 26.0).rgb;
    float3 repairs = maps.wear.sample(tileSampler, (twist + float2(4.0, 8.0)) / 19.7).rgb;
    damage *= 1.0 - 0.91 * worn;
    repairs *= 0.14 + 0.85 * worn;
    // Weight by road type and by distance from the traffic. A clean
    // main lane can still have a brittle edge beside the shoulder.
    float ageing = (lanes.wearRate + 0.41 * margin) * (1.0 - 0.85 * mask.b);
    float splits = max(damage.r, repairs.r) * ageing;
    float seal = max(damage.g, repairs.g) * ageing;
    float infill = repairs.b * ageing * (0.49 + 0.68 * margin);
    // The aerial gives a relative brightness along each stretch of
    // asphalt, smoothed through trees and vehicles.
    float value = lot.a * 1.25;
    float grey = 0.14 * value * value + aggregate * 1.96 + stain * 0.070 + weather * 0.12;
    grey *= 1.0 - track * (0.229 - 0.129 * worn);
    grey *= 1.0 - margin * (0.109 + 0.72 * stain) - 0.49 * infill;
    float3 pavement = float3(0.959, 0.985, 1.012) * max(0.032, grey);
    float sport = clamp(2.0 - mask.a * 2.0, 0.0, 1.0);
    if (sport > 0.0) {
        // Keep the real aggregate and relief beneath the thin court paint.
        float3 pigment = mix(float3(0.32, 0.092, 0.069), float3(0.079, 0.181, 0.115), smoothstep(0.0, 0.5, mask.b));
        pigment = mix(pigment, float3(0.235, 0.427, 0.53), smoothstep(0.5, 1.0, mask.b));
        pavement = mix(pavement, pigment * (0.83 + 1.6 * aggregate + weather) + pavement * 0.19, sport);
        ground = mix(ground, float3(0.27, 0.161, 0.086) + verge * float3(0.79, 0.77, 0.71), sport);
    }
    // The paint chips first at the high points of the aggregate.
    float coverage = clamp(0.65 + stain * 2.3 + weather * 1.43 - 5.3 * aggregate + 1.45 * grain.x, 0.09, 0.96);
    lines *= reach * coverage;
    pavement = mix(pavement, float3(0.69, 0.39, 0.026), lines.r);
    pavement = mix(pavement, float3(0.82, 0.81, 0.74), lines.g);
    pavement *= 1.0 - min(0.88, 0.78 * seal + 0.92 * splits);
    // Light driveways share the asphalt mask but carry extra fine aggregate.
    float loose = smoothstep(0.12, 0.69, mask.b) * smoothstep(0.7, 1.0, mask.r);
    pavement = mix(pavement, verge * (0.62 + 0.61 * value), 0.84 * loose * (1.0 - sport));
    float shade = max(0.12, mask.g * mask.g) * contact(p, f);
    sheen = shade * paved * (0.861 + 0.29 * track - 0.51 * mask.b + 0.82 * seal);
    if (wetness > 0.0) {
        pool = clamp(0.42 + 0.46 * track + weather * 4.4 - stain * 4.3 + chips * 0.68
            + splits * 0.62 + seal * 0.49, 0.0, 1.0);
        ripples = grain + float2(stain, weather) * float2(0.19, 0.28);
        lanePaint = max(lines.r, lines.g);
        pavement *= mix(1.0, mix(0.32, 0.9, lanePaint), wetness);
        ground *= 1.0 - 0.19 * wetness;
    }
    if (winter) {
        float drift = clamp(0.91 + stain * 0.47 + weather * 0.82 + chips * 0.15, 0.53, 0.995);
        float3 snow = float3(0.83, 0.914, 0.987) * drift;
        // Ploughs clear the lane first. Traffic exposes two darker paths
        // through the remaining salt, compacted snow and ice.
        float traffic = 0.73 - 0.49 * track - 0.41 * worn + 0.22 * smoothstep(0.215, 0.608, margin);
        float ice = traffic + 0.22 * grain.x + 0.86 * chips + 1.31 * weather - 1.08 * aggregate;
        ice += 0.14 * stain - 0.43 * max(lines.r, lines.g) + 0.23 * loose - 0.24 * wetness;
        float bare = clamp(0.28 + 0.16 * worn + 0.45 * track, 0.32, 0.79);
        pavement = mix(pavement * bare, snow * 0.85, smoothstep(0.11, 1.0, ice));
        ground = snow * (0.97 + 0.04 * blades.g - 0.07 * shoulder);
        surfaceRelief *= 0.24 + 0.45 * paved;
        sheen *= 0.72;
    }
    return { mix(ground, pavement, paved) * shade, surfaceRelief, ripples, sheen, pool, lanePaint };
}
