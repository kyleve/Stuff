#include <fog_pars_fragment>
uniform vec3 color, sun;
uniform sampler2D tDiffuse, ripple;
uniform float strength, time, twilight, night;
varying vec3 location;
varying vec4 mirror;

void main() {
    vec3 eye = cameraPosition - location;
    float d = length(eye);
    eye /= d;
    vec2 p = location.xz;
    vec2 flow = vec2(-0.09, 0.12) * time;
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
    gl_FragColor = vec4(water, 1.0);
    #include <colorspace_fragment>
    #include <fog_fragment>
}
