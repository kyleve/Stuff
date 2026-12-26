import * as THREE from 'three';
import { random } from '../../rendering/geometry.ts';
import { place, texture } from '../../rendering/scene-parts.ts';

type Position = [number, number, number];

export function finish(color: number, metalness = .18, roughness = .54) {
    return new THREE.MeshStandardMaterial({ color, metalness, roughness });
}

export function tube(scene: THREE.Scene, material: THREE.Material, length: number, radius: number,
    center: Position, axis: 'x' | 'y' | 'z' = 'x') {
    const pipe = place(scene, new THREE.CylinderGeometry(radius, radius, length, 20), material, center);
    if (axis === 'x') pipe.rotation.z = Math.PI / 2;
    if (axis === 'z') pipe.rotation.x = Math.PI / 2;
}

export function repeat(scene: THREE.Scene, material: THREE.Material, size: Position, positions: Position[]) {
    const pieces = new THREE.InstancedMesh(new THREE.BoxGeometry(...size), material, positions.length);
    const transform = new THREE.Matrix4();
    positions.forEach((p, i) => pieces.setMatrixAt(i, transform.makeTranslation(...p)));
    scene.add(pieces);
}

export function lamp(scene: THREE.Scene, color: number, power: number, position: Position) {
    const light = new THREE.PointLight(color, power, 10);
    light.position.set(...position);
    scene.add(light);
}

// Repeat a single piece of cladding, with any seams, holes or trim already
// in its color map. This keeps the geometry small even in panoramic exports.
export function cladding(colors: string[], across: number, down: number,
    detail?: (ctx: CanvasRenderingContext2D) => void) {
    const canvas = document.createElement('canvas');
    canvas.width = canvas.height = 512;
    const ctx = canvas.getContext('2d')!;
    const shade = ctx.createLinearGradient(0, 0, 0, 512);
    colors.forEach((color, i) => shade.addColorStop(i / (colors.length - 1), color));
    ctx.fillStyle = shade;
    ctx.fillRect(0, 0, 512, 512);
    detail?.(ctx);
    const rand = random(430);
    const paint = ctx.getImageData(0, 0, 512, 512);
    for (let i = 0; i < paint.data.length; i += 4) {
        const variation = (rand() - .5) * 15;
        for (let c = 0; c < 3; c++) paint.data[i + c] += variation;
    }
    ctx.putImageData(paint, 0, 0);
    const map = texture(canvas);
    map.wrapS = map.wrapT = THREE.RepeatWrapping;
    map.repeat.set(across, down);
    map.anisotropy = 4;
    return new THREE.MeshStandardMaterial({ map, roughness: .69 });
}

// Short shadows from a lip or a pipe stay sharp at export resolutions
// without requiring a shadow map as large as the platform.
export function shadow(scene: THREE.Scene, w: number, h: number, center: Position, opacity = .48) {
    const plane = new THREE.PlaneGeometry(w, h);
    const alpha = new THREE.BufferAttribute(new Float32Array(16), 4);
    alpha.setW(0, opacity);
    alpha.setW(1, opacity);
    plane.setAttribute('color', alpha);
    place(scene, plane, new THREE.MeshBasicMaterial({ vertexColors: true, transparent: true, depthWrite: false }), center);
}

export function seam(ctx: CanvasRenderingContext2D) {
    ctx.fillStyle = '#24170a88';
    ctx.fillRect(0, 0, 1.4, 512);
    ctx.fillRect(0, 0, 512, 2);
    ctx.fillStyle = '#fffcf199';
    ctx.fillRect(1.4, 2, 1, 512);
    ctx.fillRect(1, 2, 512, 2);
}
