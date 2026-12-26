import {
    BackSide, Color, FogExp2, HemisphereLight, MathUtils, UnsignedByteType,
    Mesh, Scene, ShaderMaterial, SphereGeometry, Vector3,
    type Texture, type WebGLRenderer,
} from 'three';
import { SunLight } from 'three/addons/lights/SunLight.js';
import type { Conditions } from '../drive/conditions.ts';
import fragmentShader from './sky.glsl?raw';
import type { Elevation } from './elevation.ts';
import { shadowLayer } from './layers.ts';
import { streetReflection } from './reflection.ts';
import type { ReflectedLight } from './reflectedLight.ts';
import type { Point } from './roads.ts';

const moon = new Vector3(-0.56, 0.64, -0.3).normalize();
const { lerp } = MathUtils;

export function daylight(scene: Scene, texture: Texture, elevation: Elevation, renderer: WebGLRenderer) {
    const fog = new FogExp2(0xbdcddc);
    scene.fog = fog;
    const sun = new Vector3();
    const twilight = { value: 0 }, night = { value: 0 }, lamps = { value: 0 }, slope = { value: 1 };
    const overcast = { value: 0 };
    const sky = new Mesh(new SphereGeometry(450, 36, 24), new ShaderMaterial({
        side: BackSide, depthWrite: false,
        uniforms: {
            sky: { value: texture }, slope, twilight, night, overcast,
            sun: { value: sun }, horizon: { value: fog.color },
        },
        vertexShader: `
            varying vec3 direction;
            void main() {
                direction = position;
                gl_Position = projectionMatrix * vec4(mat3(viewMatrix) * position, 1.0);
                gl_Position.z = gl_Position.w;
            }`,
        fragmentShader,
    }));
    sky.frustumCulled = false;
    sky.renderOrder = 10;
    const key = new SunLight(0xffeccc, 4.31);
    key.castShadow = true;
    key.shadow.camera.layers.enable(shadowLayer);
    // The two cascades share one texture. Keep enough detail for the
    // car while the next few houses also receive moving tree shadows.
    key.shadow.mapSize.set(1792, 1792);
    key.shadow.camera.far = 88;
    key.shadow.bias = -0.00017;
    key.shadow.normalBias = 0.019;
    key.shadow.radius = 1.05;
    const reflection = streetReflection(scene, renderer);
    // Without environment lighting the hemisphere supplies the full sky fill.
    const fill = reflection.type === UnsignedByteType ? 1.85 : 1.03;
    const hemisphere = new HemisphereLight();
    scene.add(sky, hemisphere, key);
    const tint = new Color(), cloud = new Color();
    const road = new Vector3();

    function update(conditions: Conditions) {
        const { sun: position, twilight: dusk, night: dark } = conditions;
        sun.copy(position);
        twilight.value = dusk;
        night.value = dark;
        lamps.value = conditions.lamps;
        overcast.value = conditions.overcast;
        // Align the panorama with high sun. Keep the clouds at their
        // original scale when the shader takes over the low solar glow.
        const scale = Math.tan(47.9 * Math.PI / 180) * Math.hypot(sun.x, sun.z) / Math.max(0.2, sun.y);
        slope.value = Math.min(scale, 1.46);
        function colour(target: Color, day: number, evening: number, midnight: number) {
            target.setHex(day).lerp(tint.setHex(evening), dusk).lerp(tint.setHex(midnight), dark);
        }
        colour(fog.color, 0xbdcddc, 0xdf897a, 0x273456);
        fog.density = lerp(lerp(0.00104, 0.0027, dusk), 0.0041, dark);
        colour(key.color, 0xffeccc, 0xffac61, 0xa0c6ff);
        key.intensity = lerp(lerp(4.31, 1.16, dusk), 0.42, dark);
        // Avoid arbitrarily long shadow projections as the sun sets.
        key.position.set(sun.x, Math.max(0.126, sun.y), sun.z).normalize().lerp(moon, dark).normalize();
        colour(hemisphere.color, 0xc4dcff, 0x97b8f7, 0x668fcc);
        colour(hemisphere.groundColor, 0x958464, 0xdd8465, 0x37304a);
        hemisphere.intensity = fill * lerp(lerp(1, 0.67, dusk), 0.4, dark);
        if (conditions.season === 'autumn') {
            key.color.lerp(tint.setHex(0xffd597), 0.87 * (1 - dusk));
        } else if (conditions.season === 'winter') {
            // Snow returns cool light to the undersides of trees and the GT.
            colour(hemisphere.groundColor, 0xd7e2ea, 0xceabc0, 0x385483);
            key.intensity *= 0.75 + 0.25 * dark;
            key.color.lerp(tint.setHex(0xfff5eb), 0.67 * (1 - dusk));
        }
        if (conditions.overcast > 0) {
            const clouds = conditions.overcast;
            const mist = conditions.mist;
            colour(cloud, 0xa4b5cc, 0x917d80, 0x374565);
            fog.color.lerp(cloud, lerp(lerp(clouds, 0.94, dark), 0.93, mist));
            fog.density = lerp(0.002 + clouds * 0.0043 + dark * 0.0018, 0.0135, mist * mist);
            key.intensity *= lerp(1, 0.08, clouds);
            key.color.lerp(tint.setHex(0xa0c6ff), clouds);
            hemisphere.color.lerp(tint.setHex(0xbbcfe9), clouds * (1 - 0.88 * dark));
            hemisphere.intensity *= 1 + clouds * (0.37 - dark * 0.2);
        }
    }

    function capture(p: Point, state: ReflectedLight) {
        return reflection.capture(road.set(p.x, elevation(p) + 1.3, p.z), state);
    }
    return { sun, fog, twilight, night, lamps, update, capture, reflection };
}

export type Lighting = ReturnType<typeof daylight>;
