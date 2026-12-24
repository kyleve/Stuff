uniform samplerCube streetColour;
uniform samplerCube streetDepth;
uniform vec3 streetOrigin;
uniform vec2 streetClip;

// Approximate the intersection with the reflected ray from this pane of
// glass or flake of paint. Each lookup gives the depth perpendicular to
// a cube face. Convert that to a radius and intersect the ray with the
// sphere centred at the camera that recorded the street.
vec3 streetLight(vec3 eye, vec3 face, float distanceToEye, float blur) {
    vec3 ray = reflect(-eye, face);
    vec3 p = cameraPosition - streetOrigin - distanceToEye * eye;
    vec3 offset = p - ray * dot(p, ray);
    float span = dot(offset, offset);
    vec3 sampleAt = ray;
    float parallax = 0.0;
    float trust = 1.0 - smoothstep(42.0, 78.0, length(p));
    for (int i = 0; i < 3; ++i) {
        float z = textureLod(streetDepth, sampleAt, 0.0).x;
        float depth = streetClip.x * streetClip.y / mix(streetClip.y, streetClip.x, z);
        vec3 axis = abs(sampleAt);
        float radius = depth / max(axis.x, max(axis.y, axis.z));
        // The sky has no parallax. If the ray misses the sphere or this
        // surface is behind the recorded depth, use the distant reflection.
        float t = sqrt(max(0.0, radius * radius - span));
        float hit = (1.0 - step(1.0, z)) * smoothstep(0.0, 2.0, t - max(0.0, dot(p, ray)));
        float correction = hit / max(t, 0.5);
        // Depth changes abruptly at branches and rooflines. Dampen
        // oscillation and fade out hits that disagree between steps.
        if (i == 2) trust *= 1.0 - smoothstep(0.09, 0.41, abs(correction - parallax) * sqrt(span));
        parallax = mix(parallax, correction, 0.8);
        sampleAt = normalize(ray + offset * parallax);
    }
    vec3 distant = textureLod(streetColour, ray, blur + 0.4).rgb;
    vec3 nearby = textureLod(streetColour, sampleAt, blur).rgb;
    return mix(distant, nearby, trust);
}
