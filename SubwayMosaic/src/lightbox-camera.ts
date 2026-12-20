import * as THREE from 'three';
import { RoomEnvironment } from 'three/addons/environments/RoomEnvironment.js';
import { buildLightbox } from './lightbox-scene.ts';
import { buildArrival } from './arrival-scene.ts';
import type { BaySign } from './bay-art.ts';
import { sceneCamera } from './scene-camera.ts';
import { platformLight, reflections } from './platform-light.ts';

// Load textures before taking the single offscreen context. Drawing stays
// synchronous so the editor and its export dialog cannot interleave tiles.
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
        const mesh = object as THREE.Mesh<THREE.BufferGeometry, THREE.Material>;
        mesh.geometry.dispose();
        materials.add(mesh.material);
    });
    for (const material of materials) {
        // The diffuser and floor reuse the color map for emission and bump.
        if (material instanceof THREE.MeshStandardMaterial || material instanceof THREE.MeshBasicMaterial) {
            material.map?.dispose();
        }
        material.dispose();
    }
}

export async function photograph(
    target: CanvasRenderingContext2D, artwork: HTMLCanvasElement | undefined, sign: BaySign,
    wall: boolean, margin: number, reserveClock: boolean, thumbnail: boolean,
) {
    const station = wall && sign.view !== 'led' && sign.view !== '3d';
    const bake = station ? await platformLight() : undefined;
    studio ??= setup();
    if (!studio) return false;
    const { renderer, context, environment } = studio;
    const { width, height } = target.canvas;
    const aspect = width / height;
    const scene = new THREE.Scene();
    scene.environment = environment.texture;
    const camera = sceneCamera(sign.view, aspect, wall, margin);
    const buffers: THREE.WebGLRenderTarget[] = [];
    const clock = reserveClock ? .07 * height : 0;
    try {
        if (sign.view === 'led') {
            buildArrival(scene, sign, wall);
        } else if (artwork) {
            const face = new THREE.CanvasTexture(artwork);
            face.colorSpace = THREE.SRGBColorSpace;
            face.anisotropy = Math.min(4, renderer.capabilities.getMaxAnisotropy());
            const floor = buildLightbox(scene, face, sign, wall, bake);
            // Small library cards keep the baked lighting without rendering
            // seven extra views of the station for reflections.
            if (station && floor && !thumbnail) reflections(renderer, scene, camera, floor, buffers);
        } else return false;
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
        for (const target of buffers) target.dispose();
        release(scene);
        renderer.setSize(1, 1, false);
    }
}
