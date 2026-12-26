uniform mat4 worldToCar;
uniform vec3 roadOrigin, headlamp;
uniform sampler2D hazeMap;
uniform float mist, seconds;
uniform bool beams;

// Integrate along the view ray only as far as the visible surface. The
// quadratic steps concentrate samples around the headlights. Farther out,
// use wind-blown patches of density just above the level of the road.
vec3 mistAlong(vec3 colour, vec3 ray, float distance) {
    vec3 origin = viewToWorld[3].xyz;
    vec3 localEye = (worldToCar * vec4(origin, 1.0)).xyz;
    vec3 forward = mat3(worldToCar) * ray;
    float end = min(distance, 154.0);
    float air = 0.0, beam = 0.0;
    vec2 wind = vec2(0.63, -0.41) * seconds;
    for (int i = 0; i < 6; i++) {
        float t = (float(i) + 0.5) / 6.0;
        float d = t * t * end;
        vec3 p = origin + ray * d;
        vec3 local = localEye + forward * d;
        float pockets = textureLod(hazeMap, (p.xz + wind) / 124.0, 3.0).g;
        float layer = 1.0 - smoothstep(0.0, 4.0, abs(p.y - roadOrigin.y - 1.45));
        air += t * smoothstep(0.184, 0.275, pockets) * layer;
        if (beams && local.z < headlamp.z) {
            float reach = headlamp.z - local.z;
            vec2 across = vec2(abs(local.x) - headlamp.x, local.y - headlamp.y + reach * 0.023);
            float width = 0.09 + reach * 0.29;
            float cone = 1.0 - smoothstep(0.33, 1.0, length(across) / width);
            beam += t * cone * (0.81 + 0.38 * pockets) / (1.0 + 0.043 * reach * reach);
        }
    }
    float density = 1.0 - exp(-air * 0.0057 * mist * end);
    return mix(colour, horizon, density) + vec3(1.0, 0.77, 0.51) * (beam * 0.008 * mist * end);
}
