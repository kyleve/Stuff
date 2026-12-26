// Reflect the village in the water film. Project from the same horizontal
// plane as the mirror camera, then break the image up with the aggregate.
// The street probe and creek share this material but have different eyes.
if (wetness > 0.0 && sheen > 0.005 && distance(cameraPosition, driverEye) < 0.001) {
    // Reproject the previous view as the car moves. The car travels with
    // the camera, while windows and signals stay put. Approximate their
    // height at 4.5 m to shift the reflection by the right share of the
    // camera motion. Both projections coincide on a fresh capture.
    float h = max(0.0, driverEye.y - roadLevel);
    float fixedShare = h / (h + 4.5) * smoothstep(1.45, 3.5, length(groundPoint - chassis.xy));
    vec3 eyeBelow = vec3(driverEye.x, roadLevel - h, driverEye.z);
    vec3 pointOnRoad = vec3(groundPoint.x, roadLevel, groundPoint.y);
    vec4 clip = roadProjection * vec4(pointOnRoad - (1.0 - fixedShare) * eyeBelow, fixedShare);
    vec2 uv = clip.xy / clip.w * 0.5 + 0.5;
    float grazing = pow(max(0.0, 1.0 - abs(dot(normalize(vViewPosition), viewMatrix[1].xyz))), 3.22);
    float jitter = fract(52.982 * fract(dot(gl_FragCoord.xy, vec2(0.06711, 0.00584)))) - 0.5;
    float blur = 0.0036 + 0.025 * (1.0 - pool);
    uv += (ripples * 1.2 + vec2(0.0, jitter * 0.29)) * vec2(0.017, blur * 3.0);
    if (raining) {
        vec2 cell = groundPoint * 3.6;
        float id = fract(dot(floor(cell), vec2(0.173, 0.739)));
        vec2 drop = fract(cell) - 0.5;
        float t = fract(seconds * 1.5 + id * 177.0);
        float ring = length(drop) - 0.48 * t;
        uv += 0.09 * drop * exp(-ring * ring * 840.0) * (1.0 - t) * pool;
    }
    float lod = mix(2.16, 0.16, pool);
    vec3 streak = vec3(0.0);
    for (int i = -3; i <= 3; i++) {
        float t = float(i) / 3.0;
        vec2 point = uv + vec2(t * jitter * 0.00094, t * (blur + 0.016));
        vec3 shine = textureLod(roadDetail, point, lod).rgb;
        streak += min(shine, vec3(6.0)) * (1.0 - 0.63 * abs(t)) * 0.22;
    }
    float coating = wetness * clamp(sheen, 0.0, 1.0) * (0.22 + 0.89 * pool);
    float rim = 1.0 - smoothstep(0.46, 0.565, abs(uv.y - 0.5));
    outgoingLight += streak * (0.147 + 0.74 * grazing) * coating * (1.0 - lanePaint * 0.55) * rim;
    outgoingLight += 0.039 * vec3(0.55, 0.75, 1.0) * grazing * coating;
}
