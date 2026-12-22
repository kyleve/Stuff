import * as THREE from 'three';
import { RoundedBoxGeometry } from 'three/addons/geometries/RoundedBoxGeometry.js';
import type { View } from '../mosaic/layout.ts';

// x/y and sizes stay in artwork units. A hundred units span one world unit.
export interface ScenePlate extends View {
    canvas: HTMLCanvasElement;
    emission?: HTMLCanvasElement;
}

type Point = [number, number, number];

export function place(scene: THREE.Object3D, geometry: THREE.BufferGeometry, material: THREE.Material, center: Point) {
    const mesh = new THREE.Mesh(geometry, material);
    mesh.position.set(...center);
    scene.add(mesh);
    return mesh;
}

export function box(scene: THREE.Object3D, material: THREE.Material, size: Point, center: Point, radius = 0) {
    const geometry = radius ? new RoundedBoxGeometry(...size, 1, radius) : new THREE.BoxGeometry(...size);
    return place(scene, geometry, material, center);
}

export function texture(canvas: HTMLCanvasElement) {
    const map = new THREE.CanvasTexture(canvas);
    map.colorSpace = THREE.SRGBColorSpace;
    return map;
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
