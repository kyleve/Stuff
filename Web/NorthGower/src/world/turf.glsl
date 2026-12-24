uniform bool spring, autumn;
attribute vec4 seed, tile, heights;
uniform sampler2D lawn, yards, patches, fields, daylight, cover;
uniform float span, width, seconds;
uniform vec2 centre;
varying vec4 blade;

vec3 shoot() {
    vec2 uv = fract(tile.zw + seed.xy);
    vec2 p = tile.xy + uv;
    vec2 local = (p - centre) / width;
    float distanceToEye = length(cameraPosition.xz - p);
    float fade = 1.0 - smoothstep(0.64 * seed.z, seed.z, distanceToEye);
    vec3 surface = textureLod(cover, local + 0.5, 0.0).rgb;
    float border = max(abs(local.x), abs(local.y));
    fade *= (1.0 - smoothstep(0.41, 0.496, border)) * (1.0 - smoothstep(0.14, 0.73, surface.r + surface.b));
    if (fade < 0.01) return vec3(tile.x, heights.x - 1.0, tile.y);

    // Use the same SW to NE diagonal as the road and tyre heights. Even
    // a few centimetres of error exposes the roots on a steep ditch bank.
    float y = uv.x + uv.y < 1.0
        ? dot(heights.xyz, vec3(1.0 - uv.x - uv.y, uv.x, uv.y))
        : dot(heights.wzy, vec3(uv.x + uv.y - 1.0, 1.0 - uv.x, 1.0 - uv.y));
    vec2 survey = p / 3584.0 + 0.5;
    vec3 plot = textureLod(yards, survey, 0.0).rgb;
    vec4 field = textureLod(fields, p / span + 0.5, 0.0);
    float wet = field.g;
    float patchiness = textureLod(patches, p / 6.4, 4.0).g - 0.224;
    float vigor = smoothstep(-0.015, 0.946, plot.r + patchiness);
    float variation = clamp(plot.b + patchiness * 2.7, 0.0, 1.0);
    fade *= 1.0 - smoothstep(0.19, 0.66, plot.g + patchiness);
    fade *= 1.0 - smoothstep(0.08, 0.42, field.r);

    vec3 grass = textureLod(lawn, p / 3.59, 3.5).rgb;
    vec3 dye = mix(vec3(1.09, 1.18, 0.73), vec3(0.46, 1.07, 0.55), vigor);
    vec3 colour = (grass + vec3(0.016, 0.022, 0.002)) * dye;
    colour *= mix(vec3(1.0), vec3(0.47, 0.65, 0.56), wet);
    if (autumn) colour *= vec3(1.49, 0.86, 0.68);
    if (spring) colour *= vec3(1.28, 1.21, 0.96);
    float sky = textureLod(daylight, survey, 0.0).g;
    float t = position.y;
    float shade = (0.52 + 1.37 * t) * (0.73 + 0.59 * seed.w);
    blade = vec4(colour * shade * surface.g, 0.16 + 0.84 * sky);
    // The normal gives the axis of a straight blade before it bends.
    float size = 0.047 + 0.058 * variation + 0.084 * wet;
    float lengthScale = size * normal.y * fade;
    float bend = t * (0.27 + 0.73 * t);
    float gust = 0.19 * sin(dot(p, vec2(1.07, 1.35)) + 2.91 * seconds);
    gust += 0.095 * sin(dot(p, vec2(3.13, -2.1)) + 4.17 * seconds);
    vec2 lean = normal.xz + vec2(0.09 + gust, -0.08 + gust * 0.63);
    p += position.xz * fade + lean * (lengthScale * bend);
    float curve = lengthScale * (t - 0.19 * dot(lean, lean) * t * t * t);
    return vec3(p.x, y + curve - 0.013 * (1.0 - t), p.y);
}
