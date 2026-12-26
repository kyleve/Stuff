// Coordinates stay on a tree when the view or the reflection camera moves.
vec3 site = cameraPosition - vViewPosition * mat3(viewMatrix);
#if defined(SEASON_MAPLE) || defined(SEASON_SHRUB)
    if (autumn) {
        float lightness = dot(diffuseColor.rgb, vec3(0.352, 0.563, 0.085));
        float hue = 0.5 + 0.25 * sin(site.x * 0.29 + site.z * 0.35)
            + 0.135 * cos(0.71 * site.z + site.x * 0.69) + 0.08 * sin(site.x * 1.29 - site.y * 1.21)
            + 0.12 * sin(site.y * 1.82 - 0.28 * site.z);
        vec3 leaf = mix(vec3(0.74, 0.99, 0.17), vec3(3.67, 1.49, 0.046), smoothstep(0.13, 0.42, hue));
        leaf = mix(leaf, vec3(3.425, 0.493, 0.028), smoothstep(0.39, 0.703, hue));
        leaf = mix(leaf, vec3(2.18, 0.084, 0.019), smoothstep(0.66, 0.92, hue));
        diffuseColor.rgb = lightness * leaf;
    }
    if (spring) {
        diffuseColor.rgb *= vec3(1.93, 1.48, 0.94);
        diffuseColor.r += 0.16 * diffuseColor.g;
    }
#endif
#ifndef SEASON_MAPLE
    if (winter) {
        float slope = dot(viewMatrix[1].xyz, normal);
        float grain = 0.5 + 0.31 * sin(8.1 * site.x + 1.4 * sin(8.7 * site.z) + 10.3 * site.y)
            + 0.18 * cos(13.2 * site.z + 1.31 * sin(3.8 * site.y + 7.4 * site.x));
        float drift = 0.09 * sin(site.x * 1.7 + site.z * 0.8) + 0.08 * sin(site.z * 4.7);
        float coat = smoothstep(0.26, 0.78, slope + drift + 0.11 * (grain - 0.5));
        #if defined(SEASON_FIR) || defined(SEASON_SHRUB)
            coat *= 0.71 * smoothstep(0.42, 1.09, 0.69 * vMapUv.y + grain * 0.31 + 0.18 + drift);
            diffuseColor.rgb *= vec3(0.51, 0.48, 0.86);
        #elif defined(SEASON_WALK)
            coat *= 0.45 + 1.16 * drift;
        #endif
        vec3 ice = vec3(0.73, 0.816, 0.88) * (0.89 + 0.09 * grain + 0.32 * drift);
        diffuseColor.rgb = mix(diffuseColor.rgb, ice, coat);
    }
#endif
