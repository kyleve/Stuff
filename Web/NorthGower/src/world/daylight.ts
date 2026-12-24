import {
    BackSide, FogExp2, HemisphereLight, UnsignedByteType,
    Mesh, Scene, ShaderMaterial, SphereGeometry, Vector3,
    type Texture, type WebGLRenderer,
} from 'three';
import { SunLight } from 'three/addons/lights/SunLight.js';
import type { Elevation } from './elevation.ts';
import { shadowLayer } from './layers.ts';
import { streetReflection } from './reflection.ts';
import type { Point } from './roads.ts';

export const sun = new Vector3(0.73, 0.74, 0.64).normalize();

export function daylight(scene: Scene, texture: Texture, elevation: Elevation, renderer: WebGLRenderer) {
    scene.fog = new FogExp2(0xbdcddc, 0.00104);
    // The brightest part of this panorama is 47.9° above the horizon.
    // Match it to the light without moving the far edge of the landscape.
    const skySlope = Math.tan(47.9 * Math.PI / 180) * Math.hypot(sun.x, sun.z) / sun.y;
    const sky = new Mesh(new SphereGeometry(450, 36, 24), new ShaderMaterial({
        side: BackSide, depthWrite: false,
        uniforms: {
            sky: { value: texture }, slope: { value: skySlope },
            sun: { value: sun }, horizon: { value: scene.fog.color },
        },
        vertexShader: `
            varying vec3 direction;
            void main() {
                direction = position;
                gl_Position = projectionMatrix * vec4(mat3(viewMatrix) * position, 1.0);
                gl_Position.z = gl_Position.w;
            }`,
        fragmentShader: `
            uniform sampler2D sky;
            uniform float slope;
            uniform vec3 sun, horizon;
            varying vec3 direction;
            void main() {
                vec3 d = normalize(direction);
                float u = (atan(d.z, d.x) - atan(sun.z, sun.x)) / 6.2831853 + 0.595;
                float v = atan(d.y * slope, length(d.xz)) / 1.5707963;
                // The longitude jumps by one full turn at the back of the
                // sphere. A wrapped derivative prevents a pale vertical seam.
                vec2 uv = vec2(u, clamp(v, 0.001, 0.999));
                vec2 dx = dFdx(uv), dy = dFdy(uv);
                dx.x -= round(dx.x);
                dy.x -= round(dy.x);
                // Recover the light before exposing the picture. The sun
                // and its immediate halo both reach the texture's limit.
                vec3 encoded = textureGrad(sky, uv, dx, dy).rgb;
                vec3 c = (exp2(encoded * 6.0) - 1.0) * vec3(0.205, 0.217, 0.214);
                c.g += max(c.b - c.r, 0.0) * 0.108;
                c += vec3(32.0, 30.0, 26.0) * smoothstep(0.999977, 0.999995, dot(d, sun));
                gl_FragColor = vec4(mix(horizon, c, smoothstep(-0.016, 0.125, d.y)), 1.0);
                #include <colorspace_fragment>
            }`,
    }));
    sky.frustumCulled = false;
    sky.renderOrder = 10;
    const key = new SunLight(0xffeccc, 4.31);
    key.position.copy(sun);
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
    scene.add(sky, new HemisphereLight(0xc4dcff, 0x958464, fill), key);

    const road = new Vector3();
    function follow(p: Point) {
        reflection.capture(road.set(p.x, elevation(p) + 1.3, p.z));
    }
    return { follow, reflection };
}
