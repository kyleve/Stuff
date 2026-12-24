// Wrap the field instead of translating the rain with the camera.
attribute vec4 seed;
uniform float seconds, speed;
uniform mat4 worldToCar;
uniform bool beams;
varying vec2 drop;
varying vec4 tint;

void main() {
    vec3 span = vec3(39.0, 17.0, 39.0);
    vec3 velocity = vec3(-1.55, -13.0 - 4.0 * seed.w, 0.85);
    vec3 offset = mod((seed.xyz + 0.5) * span + velocity * seconds - cameraPosition, span) - span * 0.5;
    vec3 p = cameraPosition + offset;
    vec3 local = (worldToCar * vec4(p, 1.0)).xyz;
    vec3 centre = mat3(viewMatrix) * offset;
    float distance = -centre.z;
    float a = smoothstep(0.48, 1.5, distance) * (1.0 - smoothstep(13.0, 19.4, length(offset)));
    if (a <= 0.0) {
        gl_Position = vec4(2.0, 0.0, 0.0, 1.0);
        return;
    }

    // The streak follows projected motion, including the relative
    // velocity of the GT. The depth buffer hides it behind solid objects.
    vec3 motion = mat3(viewMatrix) * (velocity + speed * transpose(mat3(worldToCar))[2]);
    vec2 along = motion.xy + motion.z * centre.xy / distance;
    vec2 across = normalize(vec2(along.y, -along.x) + vec2(0.0001));
    float width = 0.006 + distance * 0.0012;
    centre.xy += position.y * along * (0.01 + seed.w * 0.006) + position.x * across * width;
    gl_Position = projectionMatrix * vec4(centre, 1.0);
    drop = position.xy;
    float reach = max(-local.z - 2.0, 0.01);
    float cone = length(vec2(abs(local.x) - 0.53, local.y - 0.61)) / reach;
    float lit = beams ? (1.0 - smoothstep(0.06, 0.39, cone)) * smoothstep(0.0, 1.5, reach) : 0.0;
    tint = vec4(mix(vec3(0.49, 0.61, 0.72), vec3(1.42, 1.14, 0.85), lit),
                (0.17 + 0.18 * seed.w + 0.24 * lit) * a);
}
