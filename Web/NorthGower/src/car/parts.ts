import {
    BoxGeometry, BufferGeometry, CanvasTexture, CatmullRomCurve3, Color, CylinderGeometry, DoubleSide,
    Float32BufferAttribute, Group, LatheGeometry, Material, Mesh, MeshPhysicalMaterial, MeshStandardMaterial,
    SphereGeometry, SRGBColorSpace, TorusGeometry, TubeGeometry, Vector2, Vector3,
} from 'three';
import { RoundedBoxGeometry } from 'three/addons/geometries/RoundedBoxGeometry.js';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';
import { SlidingDoor } from './doors.ts';

export type XYZ = [number, number, number];
export const sides = [-1, 1];

export function finishes() {
    const solid = (color: number, roughness: number, metalness = 0) =>
        new MeshStandardMaterial({ color, roughness, metalness, side: DoubleSide });
    return {
        paint: new MeshPhysicalMaterial({
            color: 0x078cbe, metalness: 0.47, roughness: 0.27, clearcoat: 1, clearcoatRoughness: 0.097,
            side: DoubleSide,
        }),
        chrome: solid(0xdde4e8, 0.15, 1),
        alloy: solid(0xb9babb, 0.31, 0.83),
        polished: solid(0xeeeef0, 0.229, 0.84),
        filter: solid(0xf1e7ce, 0.53, 0.11),
        wood: solid(0x8a4a25, 0.28),
        cage: solid(0xc9352b, 0.24, 0.24),
        black: solid(0x111216, 0.55),
        seam: solid(0x031c2a, 0.64),
        recess: solid(0x075477, 0.5, 0.28),
        vinyl: solid(0x211d1b, 0.64),
        tyre: solid(0x161619, 0.78),
        tread: new MeshStandardMaterial({ color: 0x353439, roughness: 0.81, vertexColors: true, side: DoubleSide }),
        glass: new MeshPhysicalMaterial({
            color: 0x506977, roughness: 0.097, metalness: 0.18, transparent: true, opacity: 0.37,
            depthWrite: false, side: DoubleSide, clearcoat: 1, clearcoatRoughness: 0.035,
        }),
        amber: new MeshPhysicalMaterial({ color: 0xdb5d03, emissive: 0x4b1300, metalness: 0.37, roughness: 0.22, clearcoat: 1 }),
        red: new MeshPhysicalMaterial({ color: 0xaa0503, emissive: 0x5a0101, roughness: 0.26, clearcoat: 1 }),
        beam: new MeshPhysicalMaterial({ color: 0xe2e1d9, emissive: 0xffe3b6, metalness: 0.8, roughness: 0.22, clearcoat: 1 }),
        gauges: new MeshStandardMaterial({ color: 0xe3ded2, roughness: 0.28, emissive: 0xffd498 }),
        white: solid(0xe3ded2, 0.28),
    };
}

export type Finishes = ReturnType<typeof finishes>;

export function part(group: Group, material: Material, geometry: BufferGeometry, position: XYZ = [0, 0, 0]) {
    const mesh = new Mesh(geometry, material);
    mesh.position.set(...position);
    group.add(mesh);
    return mesh;
}

export function block(g: Group, m: Material, position: XYZ, size: XYZ, radius = 0) {
    return part(g, m, radius ? new RoundedBoxGeometry(...size, 2, radius) : new BoxGeometry(...size), position);
}

export function oval(g: Group, m: Material, p: XYZ, radii: XYZ) {
    const mesh = part(g, m, new SphereGeometry(1, Math.max(...radii) < 0.04 ? 10 : 24, 10), p);
    mesh.scale.set(...radii);
    return mesh;
}

// Spin a profile of radius and depth around the local z axis.
export function turn(g: Group, m: Material, section: [number, number][], p: XYZ = [0, 0, 0]) {
    const geometry = new LatheGeometry(section.map(([r, z]) => new Vector2(r, z)), 72);
    part(g, m, geometry, p).rotation.x = Math.PI / 2;
}

export function ring(g: Group, m: Material, p: XYZ, radius: number, tube: number) {
    return part(g, m, new TorusGeometry(radius, tube, 6, radius < 0.1 ? 32 : 48), p);
}

export function disc(g: Group, m: Material, p: XYZ, radius: number, depth: number) {
    const mesh = part(g, m, new CylinderGeometry(radius, radius, depth, radius < 0.04 ? 12 : 40), p);
    mesh.rotation.x = Math.PI / 2;
    return mesh;
}

export function trim(g: Group, m: Material, radius: number, points: XYZ[], closed = false) {
    const path = new CatmullRomCurve3(points.map(v => new Vector3(...v)), closed);
    const geometry = new TubeGeometry(path, Math.max(3, points.length * 2), radius, 7, closed);
    return part(g, m, geometry);
}

export function sample(steps: number, point: (t: number) => XYZ) {
    return Array.from({ length: steps + 1 }, (_, i) => point(i / steps));
}

export function surface(g: Group, m: Material, rows: XYZ[][], breaks: readonly number[] = []) {
    const geometry = new BufferGeometry();
    const cols = rows[0].length;
    const uv: number[] = [];
    const indices: number[] = [];
    for (let row = 0; row < rows.length; row++) {
        for (let col = 0; col < cols; col++) {
            uv.push(col / (cols - 1), 1 - row / (rows.length - 1));
            if (row && col && !breaks.includes(col)) {
                const i = row * cols + col;
                indices.push(i - cols - 1, i - 1, i, i - cols - 1, i, i - cols);
            }
        }
    }
    geometry.setAttribute('position', new Float32BufferAttribute(rows.flat(2), 3));
    geometry.setAttribute('uv', new Float32BufferAttribute(uv, 2));
    geometry.setIndex(indices);
    geometry.computeVertexNormals();
    return part(g, m, geometry);
}

export function label(width: number, height: number, draw: (ctx: CanvasRenderingContext2D) => void) {
    const canvas = document.createElement('canvas');
    canvas.width = width;
    canvas.height = height;
    const ctx = canvas.getContext('2d');
    if (!ctx) throw new Error('Could not allocate a vehicle decal');
    draw(ctx);
    const map = new CanvasTexture(canvas);
    map.colorSpace = SRGBColorSpace;
    map.anisotropy = 8;
    return new MeshStandardMaterial({
        map, color: new Color(1.2, 1.2, 1.2), roughness: 0.42, metalness: 0.15, alphaTest: 0.28, side: DoubleSide,
    });
}

// Keep articulation at the wheel, lamp and suspension pivots. Everything rigid
// inside each pivot can share a draw call per finish, including tiny brightwork.
export function weld(group: Group) {
    const batches = new Map<Material, BufferGeometry[]>();
    for (const child of [...group.children]) {
        if (child instanceof SlidingDoor) weld(child);
        if (!(child instanceof Mesh) || !(child.material instanceof Material)) continue;
        const mesh = child as Mesh<BufferGeometry, Material>;
        mesh.updateMatrix();
        let geometry = mesh.geometry;
        if (!geometry.index) {
            geometry.setIndex(Array.from({ length: geometry.getAttribute('position').count }, (_, i) => i));
        }
        geometry = geometry.applyMatrix4(mesh.matrix);
        const batch = batches.get(mesh.material) ?? [];
        batch.push(geometry);
        batches.set(mesh.material, batch);
        group.remove(mesh);
    }
    for (const [material, geometries] of batches) {
        const mesh = part(group, material, mergeGeometries(geometries));
        mesh.castShadow = !material.transparent;
        mesh.receiveShadow = true;
        for (const geo of geometries) geo.dispose();
    }
    return group;
}
