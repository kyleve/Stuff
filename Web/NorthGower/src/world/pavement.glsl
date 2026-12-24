varying vec2 groundPoint;
uniform sampler2D asphalt, patches, gravel, relief, lawn, localMap, regionMap, fields, paint;
uniform highp usampler2D laneIndex;
uniform sampler2D laneGeometry, daylight, yards;
uniform vec2 localOrigin, paintOrigin;
uniform float localSpan, regionSpan, paintSpan;
uniform vec4 chassis, wheels;
uniform float axle;
vec3 surfaceRelief;
float sheen;

// A tar seam changes direction at the edge of a resurfaced section.
// Integrating its width over the pixel keeps it from sparkling as it recedes.
float tarSeam(vec2 p, float chips, float variation) {
    float band = floor(p.x / 14.0);
    float phase = fract(0.754878 * band);
    float centre = 14.0 * (band + 0.5) + 6.6 * (phase - 0.5);
    float kink = abs(fract(p.y * 0.079 + phase) - 0.5) * (phase - 0.4);
    float gap = p.x - centre + kink + 0.68 * variation + 0.17 * chips;
    float size = max(0.013, fwidth(gap));
    float seal = clamp(0.043 + chips * 0.07, 0.013, 0.073);
    return (1.0 - smoothstep(0.0, size + seal, abs(gap))) * min(1.0, seal / size);
}

// Apply contact darkening directly to the sloping surface. A flat
// transparent quad intersects the road crown or clips at a ditch.
float contact(vec2 p) {
    vec2 local = mat2(chassis.z, -chassis.w, chassis.w, chassis.z) * (p - chassis.xy);
    vec2 d = abs(local);
    float gap = length(max(d - vec2(0.52, 1.56), vec2(0.0)));
    float under = 0.86 * (1.0 - smoothstep(0.0, 0.77, gap));
    vec2 wheel = local.y < 0.0 ? wheels.xy : wheels.zw;
    vec2 tyre = (d - vec2(wheel.x, axle)) * vec2(1.0 / (wheel.y + 0.091), 3.5);
    return 1.0 - max(1.0 - smoothstep(0.35, 1.65, length(tyre)), under);
}

vec2 toLine(vec2 p, vec2 a, vec2 b, bool ray) {
    vec2 axis = b - a;
    float t = max(0.0, dot(p - a, axis) / max(0.00001, dot(axis, axis)));
    return p - (a + (ray ? t : min(1.0, t)) * axis);
}

float stripe(float d, float width, float pixel) {
    float start = max(-0.5 * pixel, d - width * 0.5);
    float end = min(0.5 * pixel, d + width * 0.5);
    return max(0.0, end - start) / pixel;
}

vec4 markings(vec2 p, vec2 offset) {
    vec2 dx = dFdx(p), dz = dFdy(p);
    int id = int(texture(laneIndex, p / regionSpan + 0.5).r);
    if (id == 0) return vec4(0.0);
    vec4 ab = texelFetch(laneGeometry, ivec2(0, id), 0);
    vec4 ends = texelFetch(laneGeometry, ivec2(1, id), 0);
    vec4 road = texelFetch(laneGeometry, ivec2(2, id), 0);
    float halfWidth = road.x;
    vec2 gap = toLine(p, ab.xy, ab.zw, false);
    // Some surveyed chords are shorter than a lookup cell. Extend
    // the adjoining tangents so the paint reaches the cell boundary.
    vec2 before = toLine(p, ab.xy, ends.xy, true);
    vec2 after = toLine(p, ab.zw, ends.zw, true);
    if (dot(before, before) < dot(gap, gap)) gap = before;
    if (dot(after, after) < dot(gap, gap)) gap = after;
    float across = max(0.0, length(gap) + (offset.x + offset.y) * 0.041);
    float lane = 0.5 * (halfWidth - (halfWidth > 4.0 ? 0.535 : 0.24));
    float tread = abs(abs(across - lane + 0.42 * offset.y) - 0.795);
    float track = exp(-tread * tread * 10.0);
    if (halfWidth < 4.0) return vec4(0.0, 0.0, 0.56 * track, 0.0);
    vec2 side = gap / max(length(gap), 0.0001);
    float pixel = max(0.014, abs(dot(side, dx)) + abs(dot(side, dz)));
    float centre = halfWidth > 4.4 ?
        stripe(across - 0.122, 0.125, pixel) + stripe(across + 0.122, 0.125, pixel) :
        stripe(across, 0.133, pixel);
    float white = stripe(across - (halfWidth - 0.394), 0.1375, pixel);
    if (p.y > road.y && p.y < road.z) {
        vec4 edge = texelFetch(laneGeometry, ivec2(3, id), 0);
        float dist = gap.x < 0.0 ? edge.z : edge.w;
        white = p.y > edge.x && p.y < edge.y && dist > 0.0 ? stripe(across - dist, 0.12, pixel) : 0.0;
    }
    return vec4(centre, white, track, road.w);
}

vec3 surfaceColor(vec2 p) {
    vec2 local = (p - localOrigin) / localSpan;
    vec2 twist = mat2(0.8, -0.6, 0.6, 0.8) * p;
    float stone = texture2D(gravel, p / 3.75).g;
    float chips = stone - 0.235;
    float stain = texture2D(patches, p / 5.87).g - 0.224;
    float weather = texture2D(patches, twist / 27.0).g - 0.224;
    vec2 offset = vec2(chips * 0.42 + stain, stain * 1.24 - weather);
    #ifdef BRIDGE_DECK
    vec3 mask = vec3(1.0, 1.0, 0.0);
    #else
    vec3 detail = texture2D(localMap, local + 0.5 + offset / localSpan).rgb;
    vec3 distant = texture2D(regionMap, p / regionSpan + 0.5).rgb;
    vec3 mask = mix(detail, distant, smoothstep(0.395, 0.495, max(abs(local.x), abs(local.y))));
    #endif
    vec3 lot = texture2D(yards, (p + offset * 2.1) / 3584.0 + 0.5).rgb;
    vec3 grass = texture2D(lawn, p / 3.59).rgb;
    vec3 field = texture2D(lawn, twist / 53.0).rgb;
    // A high near-infrared response suggests vigorous grass. Keep
    // broad patches of drier sod among the healthier, cooler greens.
    float vigor = smoothstep(-0.015, 0.946, lot.r + weather + 0.82 * stain);
    float rough = smoothstep(0.38, 0.89, lot.b);
    vec3 turf = mix(vec3(0.94, 1.04, 0.74), vec3(0.33, 0.86, 0.51), vigor);
    vec3 blades = mix(grass, field, 0.23) * turf * (0.49 + field.g * 4.19);
    blades *= 0.94 + 0.37 * lot.b - 0.31 * rough;
    float earth = smoothstep(0.22, 0.74, lot.g + chips * 0.69 + weather * 0.87);
    vec3 surface = vec3(0.95, 0.92, 0.84) * (stone * 0.52 + weather * 0.32 + 0.048);
    blades = mix(blades, surface, earth);
    vec4 sampleField = texture2D(fields, (p + 1.6 * offset) / regionSpan + 0.5);
    vec3 country = sampleField.rgb / max(0.001, sampleField.a);
    // The channels encode crop, drainage and degrees clockwise from east.
    float crop = country.r * 255.0;
    float angle = country.b * 4.45058959;
    float row = dot(p, vec2(-sin(angle), cos(angle)));
    float spacing = crop > 210.0 ? 0.78 : crop > 150.0 ? 0.66 : crop > 90.0 ? 0.25 : 3.5;
    float rowContrast = 1.0 - smoothstep(0.22, 0.75, fwidth(row) / spacing);
    float furrow = 1.0 - 0.21 * rowContrast * cos(row * 6.2831853 / spacing);
    float tramline = smoothstep(0.54, 0.93, cos(row * 0.54));
    vec3 tint = crop > 210.0 ? vec3(0.74, 0.78, 0.42) : crop > 150.0 ? vec3(1.45, 1.32, 0.62)
        : crop > 90.0 ? vec3(3.62, 2.18, 1.11) : vec3(1.32, 1.54, 0.83);
    vec3 plants = (grass * 0.41 + field * 0.59) * tint;
    blades = mix(blades, plants * furrow * (1.0 - 0.13 * tramline), sampleField.a * smoothstep(5.0, 53.0, crop));
    vec3 damp = blades * vec3(0.31, 0.46, 0.42) + vec3(0.008, 0.005, 0.002);
    blades = mix(blades, damp, clamp(sampleField.g * (1.23 + stain * 1.2), 0.0, 1.0));
    float jitter = chips * 0.59 + stain * 0.95;
    float paved = smoothstep(0.24, 0.75, mask.r + jitter * 0.38);
    float shoulder = smoothstep(0.08, 1.0, mask.b + mask.r + jitter * 1.85 + weather);
    shoulder *= smoothstep(0.0, 0.29, mask.r + mask.b);
    vec4 lanes = markings(p, offset);
    vec3 verge = vec3(1.08, 1.01, 0.85) * (stone * 0.64 + 0.029 + weather * 0.46);
    vec3 ballast = vec3(0.95, 0.96, 0.98) * (stone * 0.31 + 0.032 + weather * 0.23);
    vec3 ground = mix(blades, mix(verge, ballast, lanes.a), shoulder);

    vec2 texel = p / 4.8;
    vec2 grain = texture2D(relief, texel).xy - 0.5;
    float tar = mix(texture2D(asphalt, texel).g, texture2D(asphalt, twist / 16.73).g, 0.46);
    float aggregate = clamp(tar - 0.062, -0.045, 0.132);
    vec2 dx = dFdx(p), dz = dFdy(p);
    float h = grass.g * 0.052 + stone * 0.008;
    vec2 slope = (vec2(-dz.y, dz.x) * dFdx(h) + vec2(dx.y, -dx.x) * dFdy(h)) /
        (dx.x * dz.y - dx.y * dz.x + 0.0000001);
    vec2 tilt = mix(clamp(slope, vec2(-0.53), vec2(0.53)), grain * 1.13, max(paved, shoulder));
    surfaceRelief = vec3(tilt.x, 0.0, tilt.y);

    vec2 uv = (p - paintOrigin) / paintSpan + 0.5;
    vec3 localPaint = texture2D(paint, uv).rgb * (1.0 - smoothstep(0.44, 0.49, max(abs(uv.x - 0.5), abs(uv.y - 0.5))));
    float reach = 1.0 - smoothstep(110.0, 166.0, length(p - chassis.xy));
    vec2 lines = mix(lanes.xy, vec2(0.0, 1.0), localPaint.g) * (1.0 - localPaint.r);
    lines.r = max(lines.r, localPaint.b);
    float track = lanes.b * reach;
    float worn = smoothstep(-0.056, 0.087, weather + stain * 0.36);
    float seam = tarSeam(twist, chips, stain);
    float grey = 0.127 + aggregate * 1.78 + stain * 0.217 + weather * 0.255;
    grey *= (1.0 - track * (0.224 - 0.165 * worn)) * (1.0 - seam * (0.52 - 0.44 * worn));
    vec3 pavement = vec3(0.93, 0.986, 1.015) * max(0.034, grey);
    // Painted lines wear through at the high points of the aggregate.
    float wear = clamp(0.64 + stain * 2.3 + 1.43 * weather - 4.3 * aggregate + 1.1 * grain.x, 0.11, 0.94);
    lines *= reach * wear;
    pavement = mix(pavement, vec3(0.71, 0.401, 0.026), lines.r);
    pavement = mix(pavement, vec3(0.82, 0.81, 0.74), lines.g);
    // Light driveways share the asphalt mask but carry extra fine aggregate.
    pavement = mix(pavement, verge * 1.28, 0.84 * smoothstep(0.12, 0.69, mask.b) * paved);
    float shade = max(0.12, mask.g * mask.g) * contact(p);
    sheen = shade * paved * (1.0 + 0.53 * track - 0.51 * mask.b);
    return mix(ground, pavement, paved) * shade;
}
