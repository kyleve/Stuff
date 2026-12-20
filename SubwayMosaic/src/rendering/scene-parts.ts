import * as THREE from 'three';
import { RoundedBoxGeometry } from 'three/addons/geometries/RoundedBoxGeometry.js';
import type { View } from '../mosaic/layout.ts';

// x/y and sizes stay in artwork units. A hundred units span one world unit.
export interface ScenePlate extends View {
    canvas: HTMLCanvasElement;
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
