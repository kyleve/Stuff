uniform sampler2D radiance, depth, shade;
uniform vec2 clipPlanes;
varying vec2 coord;

float ambient(float distance) {
    if (distance > 92.0) return 1.0;
    vec2 size = vec2(textureSize(shade, 0));
    vec2 p = coord * size;
    float value = 0.0, weight = 0.0;
    // Upsample across each surface independently. Sky pixels beside
    // branches and the road behind the car stay clear of dark outlines.
    for (int y = -1; y <= 1; y++) {
        for (int x = -1; x <= 1; x++) {
            vec2 s = floor(p) + vec2(x, y) + 0.5;
            vec2 pair = texture2D(shade, s / size).rg;
            float error = (distance - pair.g) / (0.034 + distance * 0.018);
            float w = 1.0 / ((1.0 + dot(p - s, p - s)) * (1.0 + error * error));
            value += pair.r * w;
            weight += w;
        }
    }
    return (value + 0.025) / (weight + 0.025);
}

void main() {
    float depthValue = texture2D(depth, coord).x;
    float d = clipPlanes.x * clipPlanes.y / mix(clipPlanes.y, clipPlanes.x, depthValue);
    vec3 light = texture2D(radiance, coord).rgb * ambient(d);
    // Keep the roll-off in linear space. A white cloud and the specular
    // glint on a chrome bumper would otherwise clip to the same white.
    light *= 1.17;
    vec3 c = max(vec3(0.0), light * (light + 0.027) / (light + 0.053));
    float peak = max(c.r, max(c.g, c.b));
    if (peak > 0.68) {
        float compressed = 1.0 - 0.1024 / (peak - 0.36);
        c = mix(c * (compressed / peak), vec3(compressed), 1.0 - 1.0 / (1.0 + 0.17 * (peak - compressed)));
    }
    gl_FragColor = vec4(c, 1.0);
    #include <colorspace_fragment>
}
