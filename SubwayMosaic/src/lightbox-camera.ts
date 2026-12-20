import * as THREE from 'three';
import { RoomEnvironment } from 'three/addons/environments/RoomEnvironment.js';
import { buildLightbox } from './lightbox-scene.ts';
import type { Lighting } from './lighting.ts';

// A single offscreen context serves the editor and its export dialog. Draw
// synchronously after decoding the face so two jobs never share a live frame.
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
        if (material instanceof THREE.MeshStandardMaterial) material.map?.dispose();
        material.dispose();
    }
}

export function photograph(
    target: CanvasRenderingContext2D, artwork: HTMLCanvasElement, light: Lighting,
    wall: boolean, margin: number, reserveClock: boolean,
) {
    studio ??= setup();
    if (!studio) return false;
    const { renderer, context, environment } = studio;
    const { width, height } = target.canvas;
    const aspect = width / height;
    const scene = new THREE.Scene();
    scene.environment = environment.texture;
    const face = new THREE.CanvasTexture(artwork);
    face.colorSpace = THREE.SRGBColorSpace;
    face.anisotropy = Math.min(4, renderer.capabilities.getMaxAnisotropy());
    // The closest corner is 0.32 camera units from center at unit depth.
    // Leave room for the casing and keep it inside very wide custom crops.
    const distance = wall ? .35 + margin * .0457 : .336;
    const fov = 2 * Math.atan(distance * Math.max(1 / aspect, .255));
    const camera = new THREE.PerspectiveCamera(THREE.MathUtils.radToDeg(fov), aspect, .1, 240);
    camera.position.set(-3.8, -1.7, 9);
    camera.lookAt(-.36, 0, 0);
    const clock = reserveClock ? .07 * height : 0;
    try {
        buildLightbox(scene, face, light, wall);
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
        release(scene);
        renderer.setSize(1, 1, false);
    }
}
