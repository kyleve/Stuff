// Work in view space so a one-metre contact shadow has the same size in
// the chase camera, on the hood and in a portrait viewport.
uniform sampler2D depth;
uniform vec2 clipPlanes;
uniform mat4 projection;
varying vec2 coord;

vec3 positionAt(vec2 uv) {
    float z = texture2D(depth, uv).x;
    float distance = clipPlanes.x * clipPlanes.y / mix(clipPlanes.y, clipPlanes.x, z);
    return vec3((2.0 * uv - 1.0) / vec2(projection[0][0], projection[1][1]), -1.0) * distance;
}

// Use the shallower change on each axis. A depth step at a silhouette
// belongs to a different surface and must not tilt the normal toward it.
vec3 tangentAt(vec3 p, vec2 centre, vec2 stepUV) {
    vec3 f = positionAt(centre + stepUV) - p;
    vec3 b = p - positionAt(centre - stepUV);
    return abs(f.z) < abs(b.z) ? f : b;
}

void main() {
    vec2 pixel = 1.0 / vec2(textureSize(depth, 0));
    vec2 centre = (floor(coord / pixel) + 0.5) * pixel;
    vec3 p = positionAt(centre);
    float d = -p.z;
    if (d > 92.0) {
        gl_FragColor = vec4(1.0, d, 0.0, 1.0);
        return;
    }
    vec3 right = tangentAt(p, centre, vec2(pixel.x, 0.0));
    vec3 up = tangentAt(p, centre, vec2(0.0, pixel.y));
    vec3 normal = normalize(cross(right, up));
    float phase = 6.2831853 * fract(52.982 * fract(dot(gl_FragCoord.xy, vec2(0.06711, 0.00584))));
    vec2 ray = vec2(cos(phase), sin(phase));
    float radius = min(59.0, 0.69 * projection[1][1] / (pixel.y * d));
    float sum = 0.0;
    for (int i = 0; i < 16; i++) {
        float t = (float(i) + 0.5) / 16.0;
        vec2 uv = centre + round(ray * (2.0 + t * t * radius)) * pixel;
        vec3 delta = positionAt(uv) - p;
        float r2 = dot(delta, delta);
        float facing = (dot(delta, normal) - 0.0016) * inversesqrt(0.00018 + r2);
        sum += max(0.0, facing - 0.076) * max(0.0, 1.0 - r2 * 0.37);
        ray = mat2(-0.73737, 0.67549, -0.67549, -0.73737) * ray;
    }
    float shadow = min(0.76, sum * (2.65 / 16.0)) * (1.0 - smoothstep(53.0, 92.0, d));
    gl_FragColor = vec4(1.0 - shadow, d, 0.0, 1.0);
}
