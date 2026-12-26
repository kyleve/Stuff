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
