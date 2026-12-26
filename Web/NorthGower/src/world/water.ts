import {
    BufferGeometry, Color, Float32BufferAttribute, Matrix4, ShaderMaterial, ShapeUtils, UniformsLib, Vector2, Vector3,
    type PerspectiveCamera,
} from 'three';
import { Reflector } from 'three/addons/objects/Reflector.js';
import type { Lighting } from './daylight.ts';
import { viewLayer } from './layers.ts';
import { nextCapture, type MirrorFrame, type MirrorView } from './mirrorView.ts';
import { proximity } from './proximity.ts';
import { clamp, type Point } from './roads.ts';
import type { Textures } from './textures.ts';
import type { Seasons } from './seasons.ts';
import { shore, waterways } from './waterways.ts';
import fragmentShader from './water.glsl?raw';

// The survey includes the water level at each point along each bank.
// Reflector expects a plane facing local +Z, so use north as local +Y.
export function waterSurface() {
    const positions: number[] = [], indices: number[] = [];
    for (const { banks } of waterways) {
        const base = positions.length / 3;
        const [outer, ...holes] = banks.map(ring => ring.map(({ x, z, y }) => {
            positions.push(x, -z, y);
            return new Vector2(x, -z);
        }));
        for (const [a, b, c] of ShapeUtils.triangulateShape(outer, holes)) {
            indices.push(base + a, base + b, base + c);
        }
    }
    const geometry = new BufferGeometry();
    geometry.setAttribute('position', new Float32BufferAttribute(positions, 3));
    geometry.setIndex(indices);
    return geometry;
}

const nearby = proximity(shore, s => 106 + s.length / 2);

export function streams(textures: Textures, camera: PerspectiveCamera, light: Lighting, year: Seasons) {
    const group = new Reflector(waterSurface(), {
        textureWidth: 768, textureHeight: 480, multisample: 0, color: 0x30443e,
        shader: {
            name: 'Creek',
            uniforms: {
                ...UniformsLib.fog, sun: { value: light.sun },
                color: { value: new Color() }, textureMatrix: { value: new Matrix4() }, tDiffuse: { value: null },
                level: { value: 0 }, strength: { value: 0 }, time: { value: 0 }, ripple: { value: null },
            },
            vertexShader: `
                #include <fog_pars_vertex>
                uniform mat4 textureMatrix;
                uniform float level;
                varying vec3 location;
                varying vec4 mirror;
                void main() {
                    vec4 p = vec4(position.xy, position.z - level, 1.0);
                    // In these local coordinates the water is at z = 0.
                    // Reproject the opposite bank at a typical tree height.
                    float h = max(0.0, cameraPosition.y - level);
                    vec3 eye = vec3(cameraPosition.x, -cameraPosition.z, -h);
                    float share = h / (h + 9.0);
                    mirror = textureMatrix * vec4(p.xyz - (1.0 - share) * eye, share);
                    location = (modelMatrix * p).xyz;
                    vec4 mvPosition = modelViewMatrix * p;
                    gl_Position = projectionMatrix * mvPosition;
                    #include <fog_vertex>
                }`,
            fragmentShader,
        },
    });
    group.getRenderTarget().texture.type = light.reflection.type;
    // A single reflection pass serves both banks. Move just the mirror plane
    // to the nearest reach. The surveyed water surface stays fixed in space.
    const material = group.material as ShaderMaterial;
    material.fog = true;
    const { uniforms } = material;
    // Reflector clones the initial uniforms. Rebind the live sky.
    uniforms.sun.value = light.sun;
    uniforms.twilight = light.twilight;
    uniforms.night = light.night;
    uniforms.winter = year.uniforms.winter;
    uniforms.ripple.value = textures.relief;
    uniforms.drift = { value: textures.patches };
    group.rotation.x = -Math.PI / 2;
    group.frustumCulled = false;
    group.layers.set(viewLayer);
    const render = group.onBeforeRender.bind(group);
    let reflected: MirrorView | undefined;
    let pending: MirrorView | undefined;
    group.onBeforeRender = (...args) => {
        if (!pending) return;
        render(...args);
        reflected = pending;
        pending = undefined;
    };
    const aim = new Vector3();
    function follow(p: Point, frame: MirrorFrame) {
        camera.getWorldDirection(aim);
        let closest = 100;
        let level = 0;
        for (const { a, b, length } of nearby(p)) {
            const dx = b.x - a.x, dz = b.z - a.z;
            const t = clamp(((p.x - a.x) * dx + (p.z - a.z) * dz) / (length * length), 0, 1);
            const x = a.x + t * dx - p.x, z = a.z + t * dz - p.z;
            if (x * aim.x + z * aim.z < -18) continue;
            const d = Math.hypot(x, z);
            if (d < closest) {
                closest = d;
                level = a.y + t * (b.y - a.y);
            }
        }
        const reflect = !year.uniforms.winter.value && closest < 100 && camera.position.y > level;
        uniforms.strength.value = reflect ? Math.min(1, (100 - closest) / 44) : 0;
        uniforms.time.value = frame.seconds;
        if (!reflect) {
            pending = reflected = undefined;
            return;
        }
        pending = nextCapture(reflected, { ...frame, camera, level });
        // Reflector stores the plane's translation in its texture matrix.
        // Keep the matching local origin while the ripples move over it.
        if (!pending) return reflected?.seconds;
        uniforms.level.value = group.position.y = level;
    }
    return { group, follow };
}
