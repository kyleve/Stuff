// Run short ballistic arcs from the two tyre contact patches trailing
// the car. The fine mist widens with speed and catches the rear lights.
attribute vec4 seed;
uniform float seconds, speed, wetness;
uniform bool tailLights;
uniform vec2 rearWheel, frontWheel;
varying vec2 drop;
varying vec4 tint;

void main() {
    vec2 axle = speed > 0.0 ? rearWheel : frontWheel;
    float side = seed.x < 0.5 ? -1.0 : 1.0;
    float force = smoothstep(3.0, 17.0, abs(speed));
    float life = fract(seconds * (2.2 + seed.w) + seed.y);
    float t = life * (0.28 + 0.14 * seed.w);
    float distance = (2.5 + 0.57 * abs(speed)) * t;
    float x = side * (axle.x + 0.085 + (seed.z - 0.39) * (0.22 + t * 2.48));
    float y = 0.047 + (1.38 + 1.46 * seed.w) * t - 4.9 * t * t;
    float z = axle.y + sign(speed) * (0.14 + distance);
    vec4 centre = modelViewMatrix * vec4(x, y, z, 1.0);
    centre.xy += position.xy * vec2(1.4, 1.0) * (0.051 + 0.41 * life);
    gl_Position = projectionMatrix * centre;
    drop = position.xy;
    float red = speed > 0.0 && tailLights ? exp(-2.6 * distance) : 0.0;
    vec3 mist = mix(vec3(0.33, 0.38, 0.45), vec3(1.0, 0.06, 0.01), red);
    float alpha = 0.034 * wetness * wetness * force * (1.0 - life) * (1.0 - life);
    tint = vec4(mist, alpha);
}
