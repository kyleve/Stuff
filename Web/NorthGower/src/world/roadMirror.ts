import {
    LinearMipmapLinearFilter, Matrix4, PerspectiveCamera, Plane, Vector3, Vector4, WebGLRenderTarget,
    type Scene, type Texture, type WebGLRenderer,
} from 'three';
import type { Conditions } from '../drive/conditions.ts';
import { lampsChanged, type ReflectedLight, type ReflectionType } from './reflection.ts';

export function roadMirror(renderer: WebGLRenderer, scene: Scene, camera: PerspectiveCamera, type: ReflectionType, lawn: Texture) {
    // Some phones have only 16 texture units. Reuse the lawn detail slot
    // while wet and let the existing gravel normal break up the grass.
    const roadDetail: { value: Texture } = { value: lawn };
    const uniforms = {
        roadDetail, wetness: { value: 0 }, raining: { value: false }, seconds: { value: 0 },
        roadProjection: { value: new Matrix4() }, roadLevel: { value: 0 }, driverEye: { value: camera.position },
    };
    const mirror = new PerspectiveCamera();
    const direction = new Vector3();
    let target: WebGLRenderTarget | undefined;
    const previousView = new Matrix4(), previousProjection = new Matrix4();
    const waterline = new Plane(), clip = new Vector4(), corner = new Vector4();
    let reflected: ReflectedLight | undefined;
    let lastCapture = -Infinity;
    function update({ wetness, rain }: Conditions, seconds: number) {
        uniforms.wetness.value = wetness;
        uniforms.raining.value = rain;
        uniforms.seconds.value = seconds;
        if (!wetness) {
            roadDetail.value = lawn;
            reflected = undefined;
        }
    }

    function capture(level: number, state: ReflectedLight) {
        if (!uniforms.wetness.value) return;
        // A parked camera in the rain still needs the ripples and drops
        // every frame. The reflected buildings can wait between updates.
        const now = uniforms.seconds.value;
        if (reflected && now - lastCapture < 0.25 && !lampsChanged(reflected, state)
            && reflected.conditions.weather === state.conditions.weather && reflected.conditions.time === state.conditions.time
            && camera.matrixWorld.equals(previousView) && previousProjection.equals(camera.projectionMatrix)) return;
        reflected = state;
        previousProjection.copy(camera.projectionMatrix);
        previousView.copy(camera.matrixWorld);
        lastCapture = now;
        const { width, height } = renderer.domElement;
        const scale = Math.min(1, 928 / width, 680 / height);
        target ??= new WebGLRenderTarget(1, 1, {
            type, generateMipmaps: true, minFilter: LinearMipmapLinearFilter,
        });
        target.setSize(Math.round(width * scale), Math.round(height * scale));
        roadDetail.value = target.texture;
        uniforms.roadLevel.value = level;
        mirror.copy(camera, false);
        // The creek and precipitation live on the driver's layer. Omit
        // them here so the two mirrors can never render one another.
        mirror.layers.set(0);
        mirror.position.y = 2 * level - camera.position.y;
        camera.getWorldDirection(direction);
        direction.y *= -1;
        mirror.up.set(0, 1, 0).applyQuaternion(camera.quaternion);
        mirror.up.x *= -1;
        mirror.up.z *= -1;
        mirror.lookAt(direction.add(mirror.position));
        mirror.updateMatrixWorld();
        uniforms.roadProjection.value.multiplyMatrices(mirror.projectionMatrix, mirror.matrixWorldInverse);
        // Clip at the water film. From below a bridge the underside
        // would otherwise hide the village reflected on the deck.
        waterline.setComponents(0, 1, 0, -level).applyMatrix4(mirror.matrixWorldInverse);
        clip.set(...waterline.normal.toArray(), waterline.constant);
        corner.set(Math.sign(clip.x), Math.sign(clip.y), 1, 1).applyMatrix4(mirror.projectionMatrixInverse);
        clip.multiplyScalar(2 / clip.dot(corner));
        const projection = mirror.projectionMatrix.elements;
        projection[2] = clip.x;
        projection[6] = clip.y;
        projection[10] = clip.z + 1;
        projection[14] = clip.w;
        mirror.projectionMatrixInverse.copy(mirror.projectionMatrix).invert();
        const previous = renderer.getRenderTarget();
        const auto = renderer.shadowMap.autoUpdate;
        renderer.shadowMap.autoUpdate = false;
        try {
            renderer.setRenderTarget(target);
            renderer.render(scene, mirror);
        } finally {
            renderer.setRenderTarget(previous);
            renderer.shadowMap.autoUpdate = auto;
        }
    }
    return { uniforms, update, capture };
}
