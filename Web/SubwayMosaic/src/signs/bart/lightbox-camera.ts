import * as THREE from 'three';
import { capture } from '../../rendering/capture.ts';
import { buildLightbox } from './lightbox-scene.ts';
import { buildArrival } from './arrival-scene.ts';
import type { BaySign } from '../bay/bay-art.ts';
import { sceneCamera } from '../../rendering/scene-camera.ts';

export function photograph(
    target: CanvasRenderingContext2D, artwork: HTMLCanvasElement | undefined, sign: BaySign,
    wall: boolean, margin: number, reserveClock: boolean,
) {
    if (!artwork && sign.view !== 'led') return false;
    const camera = sceneCamera(sign.view, target.canvas.width / target.canvas.height, wall, margin);
    return capture(target, camera, reserveClock, (scene, renderer) => {
        if (sign.view === 'led') {
            buildArrival(scene, sign, wall);
        } else if (artwork) {
            const face = new THREE.CanvasTexture(artwork);
            face.colorSpace = THREE.SRGBColorSpace;
            face.anisotropy = Math.min(4, renderer.capabilities.getMaxAnisotropy());
            buildLightbox(scene, face, sign.lighting ?? 'station', wall);
        }
    });
}
