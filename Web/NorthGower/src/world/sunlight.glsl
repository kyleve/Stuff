#ifndef BRIDGE_DECK
// Each texel describes a patch of earth. Sunlight reflected off a wall
// stays warm even when the ground beside the wall is in cool sky light.
vec3 light = texture2D(daylight, groundPoint / 3584.0 + 0.5).rgb;
reflectedLight.indirectDiffuse *= 0.14 + 0.86 * light.g;
#if NUM_DIR_LIGHTS > 0
vec3 sunlight = directionalLights[0].color * diffuseColor.rgb * RECIPROCAL_PI;
reflectedLight.indirectDiffuse += sunlight * (0.20 * light.b);
#if defined(USE_SHADOWMAP) && NUM_DIR_LIGHT_SHADOWS > 0
// Crossfade in shadow-map space. The far ground retains tree and roof
// shadows when they leave the moving, centimetre-scale shadow map.
vec2 delta = abs(vDirectionalShadowCoord[0].xy / vDirectionalShadowCoord[0].w - 0.5);
float farShade = smoothstep(0.32, 0.49, max(delta.x, delta.y));
vec3 distantSun = sunlight * light.r * max(0.0, dot(normal, directionalLights[0].direction));
reflectedLight.directDiffuse = mix(reflectedLight.directDiffuse, distantSun, farShade);
#endif
#endif
#endif

// Asphalt scatters the low angle reflection of the sky. Its specular
// lobe broadens as grit takes the polish off the wheel tracks.
#if NUM_DIR_LIGHTS > 0
vec3 eye = normalize(vViewPosition);
vec3 halfway = normalize(eye + directionalLights[0].direction);
float gloss = pow(max(0.0, dot(normal, halfway)), 21.0);
float glancing = pow(1.0 - clamp(dot(eye, normal), 0.0, 1.0), 3.0);
reflectedLight.directDiffuse *= 1.0 + 0.29 * sheen * gloss;
reflectedLight.indirectDiffuse += vec3(0.019, 0.028, 0.046) * sheen * glancing;
#endif
