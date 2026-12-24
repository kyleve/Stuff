uniform sampler2D source;
uniform bool highlights;
uniform float twilight;
varying vec2 coord;

// In the first pass, keep only bright patches. Bound each contribution
// before averaging so a one-pixel glint won't light up a whole roof.
vec3 lightAt(vec2 uv) {
    vec3 c = texture2D(source, uv).rgb;
    if (!highlights) return c;
    float value = dot(c, vec3(0.2126, 0.7152, 0.0722));
    float clip = mix(3.5, 7.5, twilight);
    float glow = smoothstep(0.5 - 0.25 * twilight, 1.16 - 0.35 * twilight, value);
    return c * (glow * clip / (clip + value));
}

void main() {
    // Each bilinear read takes in four adjacent pixels. Together they
    // cover the full 4 by 4 area that feeds this pixel.
    vec2 stepUV = 1.0 / vec2(textureSize(source, 0));
    vec2 diagonal = vec2(stepUV.x, -stepUV.y);
    vec3 sum = lightAt(coord + stepUV) + lightAt(coord - stepUV)
             + lightAt(coord + diagonal) + lightAt(coord - diagonal);
    gl_FragColor = vec4(sum * 0.25, 1.0);
}
