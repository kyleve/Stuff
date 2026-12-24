import type { Lighting } from './daylight.ts';
import {
    InstancedBufferAttribute, InstancedBufferGeometry, Mesh, PlaneGeometry, ShaderMaterial, UniformsLib,
    type Texture,
} from 'three';
import type { Elevation } from './elevation.ts';
import type { Seasons } from './seasons.ts';
import { viewLayer } from './layers.ts';
import { trees } from './neighbourhood.ts';
import { randomAt } from './random.ts';
import type { Skyline } from './skyline.ts';

export const treeRange = 335;

export function woodlandSprites(skyline: Skyline, elevation: Elevation) {
    const sites: number[] = [], shapes: number[] = [];
    for (const tree of trees) {
        const random = randomAt(tree);
        sites.push(tree.x, elevation(tree), tree.z, tree.height);
        const variant = tree.evergreen ? 5 + Math.floor(random() * 3) : Math.floor(random() * 5);
        shapes.push(tree.radius * 2.13, variant, 0.75 + random() * 0.42, treeRange);
    }
    for (const patch of skyline.woods) {
        const random = randomAt(patch);
        const width = 4.6 + patch.coverage * 12 + random() * 2.6;
        const variant = patch.height > 15 && width < 11 ? 5 + Math.floor(random() * 3) : Math.floor(random() * 5);
        sites.push(patch.x + random() * 5 - 2.5, skyline.ground(patch) - 1, patch.z + random() * 5 - 2.5, patch.height + 1);
        shapes.push(width, variant, 0.48 + random() * 0.54, 0);
    }
    return { sites: new Float32Array(sites), shapes: new Float32Array(shapes) };
}

// The two rows of the atlas are orthographic renders of the close tree
// models lit from behind and in front. Beyond the road survey, one
// instance represents the crown cover in a whole 12 m cell.
export function woodland(skyline: Skyline, elevation: Elevation, atlas: Texture, light: Lighting, year: Seasons) {
    const plane = new PlaneGeometry();
    const geometry = new InstancedBufferGeometry();
    geometry.index = plane.index;
    geometry.setAttribute('position', plane.attributes.position);
    geometry.setAttribute('uv', plane.attributes.uv);

    const { sites, shapes } = woodlandSprites(skyline, elevation);
    geometry.instanceCount = sites.length / 4;
    geometry.setAttribute('site', new InstancedBufferAttribute(sites, 4));
    geometry.setAttribute('shape', new InstancedBufferAttribute(shapes, 4));

    const material = new ShaderMaterial({
        uniforms: { ...UniformsLib.fog, ...year.uniforms, sun: { value: light.sun }, twilight: light.twilight, night: light.night, atlas: { value: atlas } },
        fog: true, alphaToCoverage: true,
        vertexShader: `
            #include <fog_pars_vertex>
            attribute vec4 site, shape;
            uniform vec3 sun;
            varying vec2 coord;
            varying vec3 shade;
            void main() {
                vec2 delta = cameraPosition.xz - site.xz;
                float radius = max(0.01, length(delta));
                vec2 eye = delta / radius;
                vec2 right = vec2(eye.y, -eye.x);
                vec3 p = site.xyz;
                p.xz += right * position.x * shape.x * 1.26;
                p.y += site.w * (0.5 + position.y * 1.26);
                vec4 mvPosition = viewMatrix * vec4(p, 1.0);
                gl_Position = projectionMatrix * mvPosition;
                shade.x = smoothstep(shape.w - 35.0, shape.w, radius);
                shade.y = shape.z;
                shade.z = smoothstep(-0.72, 0.72, dot(eye, sun.xz));
                if (shade.x == 0.0) gl_Position = vec4(2.0, 0.0, 0.0, 1.0);
                float u = dot(right, sun.xz) > 0.0 ? 1.0 - uv.x : uv.x;
                coord = vec2((u + shape.y) * 0.125, uv.y * 0.5);
                #include <fog_vertex>
            }`,
        fragmentShader: `
            #include <fog_pars_fragment>
            uniform sampler2D atlas;
            uniform float twilight, night;
            uniform bool spring, autumn, winter;
            varying vec2 coord;
            varying vec3 shade;
            void main() {
                vec4 crown = mix(texture2D(atlas, coord), texture2D(atlas, coord + vec2(0.0, 0.5)), shade.z);
                // The atlas starts with five deciduous silhouettes. Let
                // winter sky show through the far tree line past the 3D trees.
                if (coord.x < 0.625) {
                    if (winter) {
                        crown.rgb = crown.rgb * vec3(0.73, 0.41, 0.52) + vec3(0.04);
                        crown.a *= 0.42;
                    } else if (autumn) {
                        crown.rgb *= mix(vec3(6.5, 0.63, 0.33), vec3(4.89, 1.57, 0.48), shade.y);
                    } else if (spring) {
                        crown.rgb *= vec3(2.25, 1.42, 0.97);
                    }
                } else if (winter) {
                    crown.rgb += vec3(0.22) * crown.a * coord.y;
                }
                float a = smoothstep(0.14, 0.64, crown.a * shade.x);
                if (a < 0.1) discard;
                vec3 light = mix(vec3(1.0), vec3(0.53, 0.35, 0.28), twilight);
                light = mix(light, vec3(0.042, 0.062, 0.12), night);
                gl_FragColor = vec4(light * crown.rgb * shade.y, a);
                #include <colorspace_fragment>
                #include <fog_fragment>
            }`,
    });
    const grove = new Mesh(geometry, material);
    grove.frustumCulled = false;
    // Skip the six short-range reflection views.
    grove.layers.set(viewLayer);
    return grove;
}
