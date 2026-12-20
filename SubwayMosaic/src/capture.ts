import * as THREE from 'three';
import { RoomEnvironment } from 'three/addons/environments/RoomEnvironment.js';

// Share one offscreen context. A capture renders all export tiles synchronously.
function setup() {
    const canvas = document.createElement('canvas');
    const context = canvas.getContext('webgl2', { alpha: true, antialias: true });
    if (!context) return;
    const renderer = new THREE.WebGLRenderer({ canvas, context, alpha: true, antialias: true });
    const room = new RoomEnvironment();
    const generator = new THREE.PMREMGenerator(renderer);
    const environment = generator.fromScene(room, .04);
    room.dispose();
    generator.dispose();
    canvas.addEventListener('webglcontextlost', () => {
        environment.dispose();
        renderer.dispose();
        studio = undefined;
    }, { once: true });
    return { renderer, context, environment };
}

let studio: ReturnType<typeof setup>;

function release(scene: THREE.Scene) {
    const materials = new Set<THREE.Material>();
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
        for (const value of Object.values(material)) {
            if (value instanceof THREE.Texture && !value.isRenderTargetTexture) textures.add(value as THREE.Texture);
        }
        material.dispose();
    }
    for (const texture of textures) texture.dispose();
}

export function capture(
    target: CanvasRenderingContext2D, camera: THREE.PerspectiveCamera | THREE.OrthographicCamera,
    reserveClock: boolean,
    build: (scene: THREE.Scene, renderer: THREE.WebGLRenderer) => void,
) {
    studio ??= setup();
    if (!studio) return false;
    const { renderer, context, environment } = studio;
    const { width, height } = target.canvas;
    const scene = new THREE.Scene();
    scene.environment = environment.texture;
    const clock = reserveClock ? .07 * height : 0;
    try {
        build(scene, renderer);
        // Keep the multisampled GPU buffer bounded even for 8192 px files.
        // Camera offsets select adjacent parts of one projection at full scale.
        const tile = 2048;
        for (let y = 0; y < height; y += tile) {
            for (let x = 0; x < width; x += tile) {
                const w = Math.min(tile, width - x), h = Math.min(tile, height - y);
                camera.setViewOffset(width, height, x, y - clock, w, h);
                renderer.setSize(w, h, false);
                renderer.render(scene, camera);
                if (context.isContextLost() || context.drawingBufferWidth !== w || context.drawingBufferHeight !== h) return false;
                target.drawImage(renderer.domElement, x, y);
            }
        }
        return true;
    } finally {
        renderer.setRenderTarget(null);
        release(scene);
        renderer.setSize(1, 1, false);
    }
}
