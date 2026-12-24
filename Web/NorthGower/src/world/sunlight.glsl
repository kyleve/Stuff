#ifndef BRIDGE_DECK
// Each texel describes a patch of earth. Sunlight reflected off a wall
// stays warm even when the ground beside the wall is in cool sky light.
vec3 light = texture2D(daylight, groundPoint / 3584.0 + 0.5).rgb;
reflectedLight.indirectDiffuse *= 0.14 + 0.86 * light.g;
#if NUM_SUN_LIGHTS > 0
vec3 sunlight = sunLights[0].color * diffuseColor.rgb * RECIPROCAL_PI;
reflectedLight.indirectDiffuse += sunlight * (0.20 * light.b);
#if defined(USE_SHADOWMAP) && NUM_SUN_LIGHT_SHADOWS > 0
// Hand off to the ray-traced ground before the outer cascade fades
// to full sun. The treeline still casts shade well beyond this range.
float outer = sunShadowCascade[SUN_LIGHT_CASCADES - 1].z;
float farShade = smoothstep(0.68 * outer, outer, vSunShadowWorldPosition.w);
vec3 distantSun = sunlight * light.r * max(0.0, dot(normal, sunLights[0].direction));
reflectedLight.directDiffuse = mix(reflectedLight.directDiffuse, distantSun, farShade);
#endif
#endif
#endif

// Asphalt scatters the low angle reflection of the sky. Its specular
// lobe broadens as grit takes the polish off the wheel tracks.
#if NUM_SUN_LIGHTS > 0
vec3 eye = normalize(vViewPosition);
vec3 halfway = normalize(eye + sunLights[0].direction);
float gloss = pow(max(0.0, dot(normal, halfway)), 21.0);
float glancing = pow(1.0 - clamp(dot(eye, normal), 0.0, 1.0), 3.0);
reflectedLight.directDiffuse *= 1.0 + 0.29 * sheen * gloss;
reflectedLight.indirectDiffuse += vec3(0.019, 0.028, 0.046) * sheen * glancing;
#endif
