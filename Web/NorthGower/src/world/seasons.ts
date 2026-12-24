import type { MeshLambertMaterial } from 'three';
import type { Season } from '../drive/conditions.ts';
import coat from './seasons.glsl?raw';

// All resident tiles and newly loaded streets share these uniforms.
// Switching season in the preview never has to rebuild the village.
export function seasons() {
    const spring = { value: false }, autumn = { value: false }, winter = { value: false };
    const uniforms = { spring, autumn, winter };

    function decorate(material: MeshLambertMaterial, kind: 'roof' | 'fir' | 'maple' | 'shrub' | 'walk') {
        const key = material.customProgramCacheKey();
        const prepare = material.onBeforeCompile.bind(material);
        material.customProgramCacheKey = () => key + kind;
        material.onBeforeCompile = (shader, renderer) => {
            prepare(shader, renderer);
            Object.assign(shader.uniforms, uniforms);
            shader.fragmentShader = `#define SEASON_${kind.toUpperCase()}
                uniform bool spring, autumn, winter;
                ${shader.fragmentShader.replace('#include <lights_lambert_fragment>',
                    coat + '\n#include <lights_lambert_fragment>')}`;
        };
    }

    return {
        uniforms, decorate,
        update(season: Season) {
            spring.value = season === 'spring';
            autumn.value = season === 'autumn';
            winter.value = season === 'winter';
        },
    };
}

export type Seasons = ReturnType<typeof seasons>;
