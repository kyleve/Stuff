uniform sampler2D radiance, depth, shade, glow, halo;
uniform mat4 projection, viewToWorld;
uniform vec3 sun, horizon;
uniform float twilight;
uniform vec2 clipPlanes;
varying vec2 coord;
#include <mist>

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

// A little more light reaches the eye from distant scenery seen
// toward the sun. The panorama already contains its own haze.
vec3 aerialPerspective(vec3 light, vec3 ray, float d) {
    vec3 direction = mat3(viewToWorld) * normalize(ray);
    float scatter = pow(max(dot(direction, sun), 0.0), 5.0);
    float distance = min(d * length(ray), 480.0);
    float haze = 1.0 - exp(-distance * (0.000275 + 0.00065 * scatter));
    vec3 colour = mix(vec3(0.49, 0.61, 0.77), vec3(1.0, 0.88, 0.67), scatter);
    vec3 result = mix(light, mix(colour, horizon, twilight), haze);
    return mist > 0.0 ? mistAlong(result, direction, distance) : result;
}

void main() {
    float depthValue = texture2D(depth, coord).x;
    float d = clipPlanes.x * clipPlanes.y / mix(clipPlanes.y, clipPlanes.x, depthValue);
    vec3 light = texture2D(radiance, coord).rgb * ambient(d);
    vec2 position = coord * 2.0 - 1.0;
    vec3 ray = vec3(position / vec2(projection[0][0], projection[1][1]), -1.0);
    if (depthValue < 1.0) light = aerialPerspective(light, ray, d);
    light += texture2D(glow, coord).rgb * (0.044 + 0.02 * twilight);
    light += texture2D(halo, coord).rgb * (0.065 + 0.042 * twilight);
    // Keep the roll-off in linear space. A white cloud and the specular
    // glint on a chrome bumper would otherwise clip to the same white.
    light *= 1.31 * (1.0 - 0.066 * dot(position, position));
    float y = dot(light, vec3(0.2126, 0.7152, 0.0722));
    vec3 c = mix(light, vec3(y), 0.016);
    c *= mix(vec3(0.97, 1.0, 1.04), vec3(1.042, 1.0, 0.946), smoothstep(0.03, 0.58, y));
    c *= (y + 0.034) / (y + 0.109);
    c += vec3(0.0007, 0.0009, 0.0015);
    float peak = max(c.r, max(c.g, c.b));
    if (peak > 0.68) {
        float compressed = 1.0 - 0.1024 / (peak - 0.36);
        c = mix(c * (compressed / peak), vec3(compressed), 1.0 - 1.0 / (1.0 + 0.27 * (peak - compressed)));
    }
    gl_FragColor = vec4(c, 1.0);
    #include <colorspace_fragment>
    // Break up 8-bit bands in the sky without introducing temporal noise.
    float noise = fract(52.982 * fract(dot(gl_FragCoord.xy, vec2(0.06711, 0.00584))));
    gl_FragColor.rgb += (noise - 0.5) / 255.0;
}
