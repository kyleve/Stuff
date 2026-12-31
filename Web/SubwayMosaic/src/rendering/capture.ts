import { modelSurface } from './context.ts';
import * as THREE from 'three';
import { roomLight } from './room.ts';

// Share one offscreen context. A capture renders all export tiles synchronously.
function setup() {
    const surface = modelSurface();
    if (!surface) return;
    const { canvas, context } = surface;
    const renderer = new THREE.WebGLRenderer({ canvas, context, alpha: true, antialias: true });
    const environment = roomLight();
    // A library search can alternate mosaics and station signs. Keep the
    // most recent program set for each projection so opening a sign does
    // not evict the only ceramic shader, or vice versa.
    const orthographic = new Set<THREE.Material>();
    const perspective = new Set<THREE.Material>();
    canvas.addEventListener('webglcontextlost', () => {
        disposeMaterials(orthographic);
        disposeMaterials(perspective);
        environment.dispose();
        renderer.dispose();
        studio = undefined;
    }, { once: true });
    return { renderer, context, environment, orthographic, perspective };
}

let studio: ReturnType<typeof setup>;

function disposeMaterials(materials: Set<THREE.Material>) {
    for (const material of materials) material.dispose();
    materials.clear();
}

function release(scene: THREE.Scene, materials: Set<THREE.Material>) {
    // Three.js deletes a compiled program with its last material. Wait until
    // the next capture has acquired matching programs before dropping the
    // previous materials for this projection. Drop textures immediately.
    disposeMaterials(materials);
    scene.traverse(object => {
        if (object instanceof THREE.InstancedMesh) object.dispose();
        if (!(object instanceof THREE.Mesh)) return;
        const mesh = object as THREE.Mesh<THREE.BufferGeometry, THREE.Material | THREE.Material[]>;
        mesh.geometry.dispose();
        if (Array.isArray(mesh.material)) mesh.material.forEach(material => materials.add(material));
        else materials.add(mesh.material);
    });
    // Some panels reuse their color texture for relief or light emission.
    // The room environment belongs to the renderer.
    const textures = new Set<THREE.Texture>();
    for (const material of materials) {
        // The mosaic compile callback closes over its full relief buffer.
        Reflect.deleteProperty(material, 'onBeforeCompile');
        for (const value of Object.values(material)) {
            if (value instanceof THREE.Texture && !value.isRenderTargetTexture) textures.add(value as THREE.Texture);
        }
    }
    for (const texture of textures) {
        texture.dispose();
        // dispose() drops the GPU allocation. Also release the underlying
        // canvas or typed array while its material holds the program.
        texture.image = null;
    }
}

export function capture(
    target: CanvasRenderingContext2D, camera: THREE.PerspectiveCamera | THREE.OrthographicCamera,
    reserveClock: boolean,
    build: (scene: THREE.Scene, renderer: THREE.WebGLRenderer) => void,
    area = { x: 0, y: 0, width: target.canvas.width, height: target.canvas.height },
) {
    studio ??= setup();
    if (!studio) return false;
    const { renderer, context, environment } = studio;
    const materials = camera instanceof THREE.OrthographicCamera ? studio.orthographic : studio.perspective;
    const { width, height } = area;
    const scene = new THREE.Scene();
    scene.environment = environment;
    const clock = reserveClock ? .07 * height : 0;
    try {
        build(scene, renderer);
        // Keep the multisampled GPU buffer bounded even for 8192 px files.
        // Camera offsets select adjacent parts of one projection at full scale.
        const tile = 2048;
        // An off-center street corner can span several export tiles.
        // setViewOffset replaces the last crop, so retain its origin.
        const originX = camera.view?.enabled ? camera.view.offsetX : 0;
        const originY = camera.view?.enabled ? camera.view.offsetY : 0;
        for (let y = 0; y < height; y += tile) {
            for (let x = 0; x < width; x += tile) {
                const w = Math.min(tile, width - x), h = Math.min(tile, height - y);
                camera.setViewOffset(width, height, originX + x, originY + y - clock, w, h);
                renderer.setSize(w, h, false);
                renderer.render(scene, camera);
                if (context.isContextLost() || context.drawingBufferWidth !== w || context.drawingBufferHeight !== h) return false;
                target.drawImage(renderer.domElement, area.x + x, area.y + y);
            }
        }
        return true;
    } finally {
        renderer.setRenderTarget(null);
        release(scene, materials);
        renderer.setSize(1, 1, false);
    }
}
