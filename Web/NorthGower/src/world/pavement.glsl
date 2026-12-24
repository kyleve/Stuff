varying vec2 groundPoint;
uniform sampler2D asphalt, patches, gravel, relief, lawn, localMap, regionMap, fields, paint;
uniform vec2 localOrigin, paintOrigin;
uniform float localSpan, regionSpan, paintSpan;
uniform vec4 chassis, wheels;
uniform float axle;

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

vec3 surfaceColor(vec2 p) {
    vec2 local = (p - localOrigin) / localSpan;
    float flecks = texture2D(gravel, p / 1.54).g;
    float stain = texture2D(patches, p / 4.8).g;
    vec2 offset = vec2(flecks - 0.085, stain - 0.19) * 0.51;
    #ifdef BRIDGE_DECK
    vec3 mask = vec3(1.0, 1.0, 0.0);
    #else
    vec3 detail = texture2D(localMap, local + 0.5 + offset / localSpan).rgb;
    vec3 distant = texture2D(regionMap, p / regionSpan + 0.5).rgb;
    vec3 mask = mix(detail, distant, smoothstep(0.395, 0.495, max(abs(local.x), abs(local.y))));
    #endif
    vec2 twist = mat2(0.8, -0.6, 0.6, 0.8) * p;
    // Multiple scales break up the conspicuous repetition of repaired asphalt.
    float fade = smoothstep(0.028, 0.24, texture2D(patches, twist / 14.7).g);
    float tar = mix(texture2D(asphalt, p / 5.4).g, texture2D(asphalt, twist / 7.2).g, fade);
    float grit = texture2D(relief, p / 5.4).r - 0.5;
    vec3 stone = vec3(0.92, 0.945, 1.0) * max(0.009, tar * (0.52 + fade * 0.31) + grit * 0.19 + 0.012);
    vec3 grass = texture2D(lawn, p / 4.1).rgb;
    vec3 field = texture2D(lawn, twist / 58.0).rgb;
    vec3 blades = mix(grass, field, 0.2) * vec3(0.56, 1.02, 0.53);
    blades *= 0.47 + field.g * 5.4;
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
    blades = mix(blades, damp, clamp(sampleField.g * (1.02 + stain * 1.2), 0.0, 1.0));
    vec3 verge = vec3(1.18, 1.09, 0.88) * (flecks * 1.26 + 0.025);
    float jitter = (flecks - 0.1) * 3.2 + (stain - 0.165) * 1.2;
    float paved = smoothstep(0.27, 0.72, mask.r + jitter * 0.48);
    float shoulder = smoothstep(0.19, 0.89, mask.b + mask.r + jitter);
    // Light driveways share the asphalt mask but carry extra fine aggregate.
    stone = mix(stone, verge * 1.57, 0.76 * smoothstep(0.1, 0.57, mask.b) * paved);
    vec2 lines = texture2D(paint, (p - paintOrigin) / paintSpan + 0.5).rg;
    lines = smoothstep(vec2(0.06), vec2(0.77), lines);
    lines *= 1.0 - smoothstep(0.38, 0.49, length(p - paintOrigin) / paintSpan);
    float wear = (0.48 + 0.29 * fade) * clamp(1.0 + jitter * 0.39, 0.26, 1.12);
    stone = mix(stone, vec3(0.76, 0.46, 0.026), lines.r * wear);
    stone = mix(stone, vec3(0.86, 0.83, 0.75), lines.g * wear);
    vec3 ground = mix(blades, verge, shoulder);
    return mix(ground, stone, paved) * max(0.12, mask.g * mask.g) * contact(p);
}
