varying vec2 groundPoint;
uniform sampler2D asphalt, patches, gravel, relief, lawn, localMap, regionMap;
uniform vec2 localOrigin;
uniform float localSpan, regionSpan;

vec3 surfaceColor(vec2 p) {
    vec2 local = (p - localOrigin) / localSpan;
    float flecks = texture2D(gravel, p / 1.54).g;
    float stain = texture2D(patches, p / 4.8).g;
    vec2 offset = vec2(flecks - 0.085, stain - 0.19) * 0.51;
    vec3 detail = texture2D(localMap, local + 0.5 + offset / localSpan).rgb;
    vec3 distant = texture2D(regionMap, p / regionSpan + 0.5).rgb;
    vec3 mask = mix(detail, distant, smoothstep(0.395, 0.495, max(abs(local.x), abs(local.y))));
    vec2 twist = mat2(0.8, -0.6, 0.6, 0.8) * p;
    // Multiple scales break up the conspicuous repetition of repaired asphalt.
    float fade = smoothstep(0.028, 0.24, texture2D(patches, twist / 14.7).g);
    float tar = mix(texture2D(asphalt, p / 5.4).g, texture2D(asphalt, twist / 7.2).g, fade);
    float grit = texture2D(relief, p / 5.4).r - 0.5;
    vec3 stone = vec3(0.92, 0.945, 1.0) * max(0.009, tar * (0.52 + fade * 0.31) + grit * 0.19 + 0.012);
    vec3 grass = texture2D(lawn, p / 4.1).rgb;
    vec3 field = texture2D(lawn, twist / 58.0).rgb;
    vec3 blades = mix(grass, field, 0.2) * vec3(0.54, 1.07, 0.51);
    blades *= 0.47 + field.g * 5.4;
    vec3 verge = vec3(1.18, 1.09, 0.88) * (flecks * 1.26 + 0.025);
    float jitter = (flecks - 0.1) * 3.2 + (stain - 0.165) * 1.2;
    float paved = smoothstep(0.27, 0.72, mask.r + jitter * 0.48);
    float shoulder = smoothstep(0.19, 0.89, mask.b + mask.r + jitter);
    vec3 ground = mix(blades, verge, shoulder);
    return mix(ground, stone, paved) * max(0.12, mask.g * mask.g);
}
