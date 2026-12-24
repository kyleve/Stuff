import {
    BackSide, CubeCamera, DirectionalLight, FogExp2, HemisphereLight,
    Mesh, PerspectiveCamera, RepeatWrapping, Scene, ShaderMaterial, SphereGeometry, Vector3, WebGLCubeRenderTarget,
    type Texture, type WebGLRenderer,
} from 'three';
import type { Elevation } from './elevation.ts';
import type { Point } from './roads.ts';

export const sun = new Vector3(0.73, 0.74, 0.64).normalize();
const across = new Vector3(sun.z, 0, -sun.x).normalize();
const upward = new Vector3().crossVectors(sun, across);

export function daylight(scene: Scene, texture: Texture, elevation: Elevation) {
    scene.fog = new FogExp2(0xc9d4dd, 0.00271);
    texture.wrapS = RepeatWrapping;
    const sky = new Mesh(new SphereGeometry(450, 36, 24), new ShaderMaterial({
        side: BackSide, depthWrite: false,
        uniforms: { sky: { value: texture }, sun: { value: sun }, horizon: { value: scene.fog.color } },
        vertexShader: `
            varying vec3 direction;
            void main() {
                direction = position;
                gl_Position = projectionMatrix * vec4(mat3(viewMatrix) * position, 1.0);
                gl_Position.z = gl_Position.w;
            }`,
        fragmentShader: `
            uniform sampler2D sky;
            uniform vec3 sun, horizon;
            varying vec3 direction;
            void main() {
                vec3 d = normalize(direction);
                float u = (atan(d.z, d.x) - atan(sun.z, sun.x)) / 6.2831853 + 0.595;
                float v = atan(d.y * 1.71, length(d.xz)) / 1.5707963;
                // The longitude jumps by one full turn at the back of the
                // sphere. A wrapped derivative prevents a pale vertical seam.
                vec2 uv = vec2(u, clamp(v, 0.001, 0.999));
                vec2 dx = dFdx(uv), dy = dFdy(uv);
                dx.x -= round(dx.x);
                dy.x -= round(dy.x);
                vec3 c = textureGrad(sky, uv, dx, dy).rgb * 1.22;
                c = mix(c, vec3(0.21, 0.54, 0.86), 0.19 * (1.0 - smoothstep(0.26, 0.63, c.r)));
                float glare = max(dot(d, sun), 0.0);
                c += vec3(1.0, 0.78, 0.45) * (0.12 * pow(glare, 44.0) + 3.6 * pow(glare, 1630.0));
                gl_FragColor = vec4(mix(horizon, c, smoothstep(-0.016, 0.125, d.y)), 1.0);
                #include <colorspace_fragment>
            }`,
    }));
    sky.frustumCulled = false;
    sky.renderOrder = 10;
    const key = new DirectionalLight(0xffeccc, 4.31);
    key.castShadow = true;
    key.shadow.mapSize.set(2048, 2048);
    Object.assign(key.shadow.camera, { left: -28, right: 28, top: 28, bottom: -28, near: 1, far: 150 });
    key.shadow.camera.updateProjectionMatrix();
    key.shadow.bias = -0.00017;
    key.shadow.normalBias = 0.019;
    key.shadow.radius = 1.05;
    scene.add(sky, new HemisphereLight(0xc4dcff, 0x958464, 1.03), key, key.target);

    // The body catches the actual road, trees and rooftops at driving height.
    // Only refresh the reflection probe after travelling beyond its immediate surroundings.
    const target = new WebGLCubeRenderTarget(128);
    const probe = new CubeCamera(0.15, 85, target);
    const last = new Vector3(Infinity, 0, Infinity);
    const aim = new Vector3();
    const texel = (key.shadow.camera.right - key.shadow.camera.left) / key.shadow.mapSize.width;
    function follow(p: Point, camera: PerspectiveCamera, renderer: WebGLRenderer) {
        camera.getWorldDirection(aim);
        aim.multiplyScalar(7);
        aim.x += p.x;
        aim.z += p.z;
        aim.y = elevation(p);
        // Align the light to the same texel grid as the car moves. Otherwise
        // thin branches flicker between neighbouring samples on the pavement.
        for (const axis of [across, upward]) {
            const distance = aim.dot(axis);
            aim.addScaledVector(axis, Math.round(distance / texel) * texel - distance);
        }
        key.target.position.copy(aim);
        key.position.copy(aim).addScaledVector(sun, 68);
        if (Math.hypot(last.x - p.x, last.z - p.z) < 29) return;
        last.set(p.x, elevation(p) + 1.3, p.z);
        probe.position.copy(last);
        // The scenery also uses image-based lighting. Reusing the previous
        // environment while capturing its replacement feeds reflections back
        // into themselves and compiles a second set of shaders on the first bend.
        scene.environment = null;
        renderer.shadowMap.autoUpdate = false;
        probe.update(renderer, scene);
        renderer.shadowMap.autoUpdate = true;
        scene.environment = target.texture;
        scene.environmentIntensity = 1.04;
    }
    return { follow };
}
