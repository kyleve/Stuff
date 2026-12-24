// Tiny lenses stay fixed to the metal rather than sliding with the
// camera. Fade out when their footprint falls below a screen pixel.
vec3 droplets(vec3 face) {
    vec2 p = coatPoint.xz * 54.0;
    float pixel = max(length(dFdx(p)), length(dFdy(p)));
    float coverage = moisture * smoothstep(0.34, 0.88, face.y) * (1.0 - smoothstep(0.15, 0.49, pixel));
    if (coverage <= 0.0) return face;
    vec3 hash = fract(floor(p).xyx * vec3(0.1031, 0.1030, 0.0973));
    hash += dot(hash, hash.yzx + 33.33);
    hash = fract((hash.xxy + hash.yzz) * hash.zyx);
    float size = 0.043 + 0.171 * hash.z * hash.z;
    vec2 xy = (fract(p) - 0.23 - hash.xy * 0.54) / size;
    float r = dot(xy, xy);
    float rim = clamp(pixel / size, 0.08, 0.95);
    float film = coverage * (1.0 - smoothstep(1.0 - rim, 1.0 + rim, r));
    vec3 slope = xy.x * cross(face, coatAxis) + xy.y * coatAxis;
    return normalize(face + 0.89 * film * slope);
}
