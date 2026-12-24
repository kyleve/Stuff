reflectedLight.indirectDiffuse *= 0.14 + 0.86 * light.g;
#if NUM_SUN_LIGHTS > 0
vec3 sunlight = sunLights[0].color * diffuseColor.rgb * RECIPROCAL_PI;
reflectedLight.indirectDiffuse += sunlight * (0.20 * light.b);
#if defined(USE_SHADOWMAP) && NUM_SUN_LIGHT_SHADOWS > 0
// Switch to the ray-traced sun before the outer cascade fades.
// Tree shadows and overhangs then remain visible down the street.
float outer = sunShadowCascade[SUN_LIGHT_CASCADES - 1].z;
float farShade = smoothstep(0.68 * outer, outer, vSunShadowWorldPosition.w);
// The baked ray only matches the original afternoon light. Keep the
// other direct lights (especially headlights) in the accumulated colour.
vec3 baked = normalize(mat3(viewMatrix) * vec3(0.73, 0.74, 0.64));
float matchSun = smoothstep(0.67, 0.99, dot(baked, sunLights[0].direction));
float shade = mix(1.0 - 0.36 * (1.0 - light.g), light.r, matchSun);
reflectedLight.directDiffuse *= mix(1.0, shade, farShade);
#endif
#endif
