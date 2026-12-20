import * as THREE from 'three';
import { noise } from '../../rendering/noise.ts';
import { texture } from '../../rendering/scene-parts.ts';

// Vary the paint across the casting as well as at the scale of a grain.
// Use a small map so repeated steel uprights can share the same finish.
export function coating(color: number, repeatX: number, repeatY: number, metalness: number) {
    const canvas = document.createElement('canvas');
    canvas.width = canvas.height = 256;
    const ctx = canvas.getContext('2d')!;
    const image = ctx.createImageData(256, 256);
    for (let y = 0; y < 256; y++) for (let x = 0; x < 256; x++) {
        const grain = 34 * noise(x / 23, y / 27) + 52 * noise(x / 3, y / 3) + 90 * noise(x, y);
        const i = (x + 256 * y) * 4;
        image.data[i] = image.data[i + 1] = image.data[i + 2] = 211 + grain;
        image.data[i + 3] = 255;
    }
    ctx.putImageData(image, 0, 0);
    const map = texture(canvas);
    map.wrapS = map.wrapT = THREE.RepeatWrapping;
    map.repeat.set(repeatX, repeatY);
    return new THREE.MeshStandardMaterial({
        color, map, bumpMap: map, bumpScale: .024, roughness: metalness ? .42 : .84, metalness,
    });
}

export function contactShadow() {
    const canvas = document.createElement('canvas');
    canvas.width = canvas.height = 128;
    const ctx = canvas.getContext('2d')!;
    const fade = ctx.createRadialGradient(64, 64, 0, 64, 64, 64);
    fade.addColorStop(0, '#100a06ea');
    fade.addColorStop(.34, '#100a069b');
    fade.addColorStop(1, '#100a0600');
    ctx.fillStyle = fade;
    ctx.fillRect(0, 0, 128, 128);
    return new THREE.MeshBasicMaterial({ map: texture(canvas), transparent: true, depthWrite: false });
}
