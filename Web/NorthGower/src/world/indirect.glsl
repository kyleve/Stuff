reflectedLight.indirectDiffuse *= 0.14 + 0.86 * light.g;
#if NUM_SUN_LIGHTS > 0
vec3 sunlight = sunLights[0].color * diffuseColor.rgb * RECIPROCAL_PI;
reflectedLight.indirectDiffuse += sunlight * (0.20 * light.b);
#if defined(USE_SHADOWMAP) && NUM_SUN_LIGHT_SHADOWS > 0
// Switch to the ray-traced sun before the outer cascade fades.
// Tree shadows and overhangs then remain visible down the street.
float outer = sunShadowCascade[SUN_LIGHT_CASCADES - 1].z;
float farShade = smoothstep(0.68 * outer, outer, vSunShadowWorldPosition.w);
vec3 distantSun = sunlight * light.r * max(0.0, dot(normal, sunLights[0].direction));
reflectedLight.directDiffuse = mix(reflectedLight.directDiffuse, distantSun, farShade);
#endif
#endif
