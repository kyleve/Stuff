#include <fog_pars_fragment>
uniform vec3 color, sun;
uniform bool winter;
uniform sampler2D tDiffuse, ripple, drift;
uniform float strength, time, twilight, night;
varying vec3 location;
varying vec4 mirror;

void main() {
    vec3 eye = cameraPosition - location;
    float d = length(eye);
    eye /= d;
    vec2 p = location.xz;
    vec2 flow = winter ? vec2(0.0) : vec2(-0.09, 0.12) * time;
    vec2 waves = texture2D(ripple, (p + flow) / vec2(58.0, 24.0)).xy - 0.5;
    waves += texture2D(ripple, (p.yx - flow) / vec2(19.0, 38.0)).yx - 0.5;
    vec3 normal = normalize(vec3(waves.x * 0.5, 1.0, waves.y * 0.55));
    float fresnel = pow(clamp(1.0 - dot(eye, normal), 0.0, 1.0), 3.0);
    float ambient = mix(mix(1.0, 0.53, twilight), 0.1, night);
    vec3 sky = vec3(0.25, 0.35, 0.41) * ambient;
    if (strength > 0.0) {
        vec2 uv = mirror.xy / mirror.w + waves * vec2(0.042, 0.16);
        sky = mix(sky, texture2D(tDiffuse, clamp(uv, 0.002, 0.998)).rgb, strength);
    }
    vec3 reflected = reflect(-eye, normal);
    float sparkle = max(dot(reflected, sun), 0.0);
    vec3 water = mix(color * ambient, sky, 0.19 + 0.64 * fresnel);
    water += vec3(1.0, 0.93, 0.77) * 1.72 * ambient * pow(sparkle, 490.0);
    if (winter) {
        // Frost collects along the joints between sheets of ice.
        float glaze = texture2D(ripple, p / 68.0).b;
        float powder = texture2D(ripple, p.yx / 16.2).b;
        vec2 q = p / 5.9 + waves * 0.19;
        q += vec2(sin(p.y * 0.72), cos(p.x * 0.43)) * 0.057;
        vec2 nearest = vec2(10.0);
        for (int i = -1; i <= 1; ++i) {
            for (int j = -1; j <= 1; ++j) {
                vec2 cell = floor(q) + vec2(float(i), float(j));
                vec2 seed = fract(sin(mat2(51.32, 12.33, 78.24, 41.72) * cell) * 43758.5);
                float gap = length(cell + 0.13 + 0.74 * seed - q);
                nearest = vec2(min(gap, nearest.x), min(nearest.y, max(gap, nearest.x)));
            }
        }
        float gap = nearest.y - nearest.x;
        float aa = max(fwidth(gap), 0.019);
        float seam = (1.0 - smoothstep(0.0, aa, gap)) * (0.018 / aa);
        vec2 bank = p * vec2(0.0036, 0.0083) + waves * 0.002;
        float snow = 0.61 * texture2D(drift, bank).g + 0.27 * texture2D(drift, bank.yx * 2.7).r;
        float dust = smoothstep(0.169, 0.366, snow + 0.127 * glaze + 0.053 * powder + 0.043 * seam);
        vec3 ice = mix(vec3(0.205, 0.301, 0.36), vec3(0.68, 0.78, 0.875), dust);
        water = ice * ambient * (0.6 + powder * 0.43 + 0.17 * fresnel);
    }
    gl_FragColor = vec4(water, 1.0);
    #include <colorspace_fragment>
    #include <fog_fragment>
}
