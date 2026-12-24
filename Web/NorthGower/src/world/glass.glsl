// The light paint on mullions and raised garage panels remains opaque.
float pane = 1.0 - smoothstep(0.051, 0.19, sampledDiffuseColor.g);
vec3 eye = inverseTransformDirection(normalize(vViewPosition), viewMatrix);
vec3 face = inverseTransformDirection(normal, viewMatrix);
float facing = clamp(dot(face, eye), 0.06, 1.0);
vec3 reflection = streetLight(eye, face, length(vViewPosition), 1.28);
float fresnel = 0.195 + 0.62 * pow(1.0 - facing, 4.0);

// Intersect the view ray with a shallow room behind the glass. The
// sill, head and reveals occlude different amounts of the back wall
// as the camera passes. Curtains sit closer to the window than the wall.
vec2 uv = vMapUv;
vec2 ray = -vec2(dot(eye, cross(vec3(0.0, 1.0, 0.0), face)), eye.y) / facing;
vec2 boundary = mix(uv, 1.0 - uv, step(vec2(0.0), ray)) / max(abs(ray), vec2(0.0001));
float depth = min(0.86, min(boundary.x, boundary.y));
vec2 wall = uv + depth * ray;
float back = smoothstep(0.81, 0.86, depth);
float leak = exp(-5.0 * depth);
vec3 roomTint = mix(vec3(0.54, 0.68, 0.77), vec3(1.0, 0.76, 0.56), room);
vec3 inside = roomTint * (0.009 + 0.045 * leak + 0.009 * back * wall.y);
vec2 fabric = uv + ray * 0.095;
float fold = 0.7 + 0.3 * cos(fabric.x * 111.0);
float gap = abs(fabric.x - 0.5) - (0.18 + 0.29 * fract(room * 5.3));
float curtain = smoothstep(-0.012, 0.006, gap) * (1.0 - smoothstep(0.46, 0.506, abs(fabric.x - 0.5)));
float blind = smoothstep(0.0, 0.014, fabric.y - 0.85 * smoothstep(0.0, 0.39, room) - 0.12);
float slats = 0.87 + 0.13 * cos(fabric.y * 176.0) * (1.0 - smoothstep(0.005, 0.025, fwidth(fabric.y)));
inside += roomTint * (0.066 * curtain * fold + 0.101 * blind * slats) * smoothstep(0.0, 0.21, depth);
vec3 glass = mix(inside, reflection * vec3(1.27, 1.5, 1.58) + vec3(0.01, 0.041, 0.064), fresnel);
outgoingLight = mix(outgoingLight, glass, pane);
