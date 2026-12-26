// The light paint on mullions and raised garage panels remains opaque.
#ifdef GARAGE_DOOR
float pane = 1.0 - smoothstep(0.009, 0.048, sampledDiffuseColor.g);
#else
float pane = 1.0 - smoothstep(0.051, 0.19, sampledDiffuseColor.g);
#endif
vec3 eye = inverseTransformDirection(normalize(vViewPosition), viewMatrix);
vec3 face = inverseTransformDirection(normal, viewMatrix);
float facing = clamp(dot(face, eye), 0.06, 1.0);
vec3 reflection = streetLight(eye, face, length(vViewPosition), 1.28);
float fresnel = 0.195 + 0.62 * pow(1.0 - facing, 4.0);

#ifdef GARAGE_DOOR
vec3 inside = vec3(0.007, 0.011, 0.013);
#else
// Intersect the view ray with a shallow room behind the glass. The
// sill, head and reveals occlude different amounts of the back wall
// as the camera passes. Curtains sit closer to the window than the wall.
// MSAA can cover the edge of a pane while the pixel centre lies
// outside it. Keep the ray inside the room. A negative hit distance
// at a grazing angle can overflow the exponential and spread through glare.
vec2 uv = clamp(vMapUv, 0.0, 1.0);
vec2 ray = -vec2(dot(eye, cross(vec3(0.0, 1.0, 0.0), face)), eye.y) / facing;
vec2 boundary = mix(uv, 1.0 - uv, step(vec2(0.0), ray)) / max(abs(ray), vec2(0.0001));
#ifdef SHOP_WINDOW
// The unobstructed shop window reveals a deeper space than a house.
// Place the lit ceiling above the shelving. As the driver passes, the
// shelf ends and pools of light slide behind the real metal uprights.
float depth = min(1.34, min(boundary.x, boundary.y));
vec2 wall = uv + depth * ray;
vec2 surface = vec2(mix(depth * 0.74, wall.x, smoothstep(1.32, 1.34, depth)), wall.y);
float ceiling = step(boundary.y, depth + 0.0001) * step(0.0, ray.y);
vec2 lights = abs(fract(vec2(wall.x * 2.0, depth * 1.73)) - 0.5);
float strip = (1.0 - smoothstep(0.28, 0.33, lights.x)) * (1.0 - smoothstep(0.04, 0.09, lights.y));
float floorHit = step(boundary.y, depth + 0.0001) - ceiling;
float rack = smoothstep(0.07, 0.1, surface.y) * (1.0 - smoothstep(0.62, 0.66, surface.y));
float shelf = fract(surface.y * 7.0);
vec2 cell = floor(surface * vec2(29.0, 7.0));
float item = fract(52.982 * fract(dot(cell, vec2(0.06711, 0.00584)) + room));
float filled = smoothstep(0.07, 0.14, shelf) * (1.0 - smoothstep(0.32 + 0.47 * item, 0.88, shelf));
filled *= 1.0 - smoothstep(0.012, 0.05, fwidth(surface.x));
vec3 stock = mix(vec3(0.036, 0.065, 0.077), vec3(0.112, 0.063, 0.029), item);
float counter = 1.0 - smoothstep(0.31, 0.34, surface.y);
float divider = smoothstep(0.68, 0.71, surface.x) * (1.0 - smoothstep(0.79, 0.83, surface.y));
vec3 office = vec3(0.073, 0.058, 0.044) * counter + vec3(0.039, 0.046, 0.05) * divider;
vec3 inside = vec3(0.018, 0.014, 0.011) + mix(office, rack * filled * stock, step(0.59, room));
inside += ceiling * (0.018 + strip * 0.83) * vec3(1.0, 0.94, 0.78) + floorHit * 0.022;
fresnel *= 0.85;
inside = mix(inside, vec3(1.0, 0.665, 0.33) * (inside * 4.1 + vec3(0.119 + 0.25 * smoothstep(0.36, 0.93, wall.y))), lamps);
#else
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
// Give each room a stable source of light behind the fabric.
float lit = smoothstep(0.37, 0.48, room);
vec3 warmth = mix(vec3(1.0, 0.475, 0.184), vec3(1.0, 0.734, 0.39), fract(room * 2.35));
float ceilingLight = 0.082 + 0.128 * room + 0.19 * pow(clamp(wall.y + 0.08, 0.0, 1.0), 2.0);
float bulb = exp(-8.0 * length(wall - vec2(fract(room * 3.2), 0.46)));
float litBack = (0.23 + back * 0.77) * ceilingLight + back * bulb * 0.66;
float shadow = 1.0 - 0.54 * blind * (1.8 - slats);
float folds = mix(1.0, 0.36 + 0.36 * fold, curtain);
vec3 lamp = warmth * (litBack * shadow * folds + 0.037 + curtain * fold * 0.04) * 2.24;
inside = mix(inside, mix(inside * 0.11, lamp, lit), lamps);
#endif
#endif
vec3 glass = mix(inside, reflection * vec3(1.27, 1.5, 1.58) + vec3(0.01, 0.041, 0.064), fresnel);
outgoingLight = mix(outgoingLight, glass, pane);
