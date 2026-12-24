import {
    BufferGeometry, Color, DoubleSide, Float32BufferAttribute, Mesh, MeshLambertMaterial, Vector3,
    type InstancedBufferAttribute, type Texture,
} from 'three';
import type { Point } from './roads.ts';

export function buildingFrame(house: Point & { yaw: number }, baseY: number, solid: Faces) {
    const { yaw } = house;
    const sin = Math.sin(yaw), cos = Math.cos(yaw);
    const v = (x: number, y: number, z: number) =>
        new Vector3(house.x + x * cos + z * sin, baseY + y, house.z - x * sin + z * cos);
    const box = (x: number, base: number, z: number, w: number, h: number, d: number, tint: Color) => {
        const a = x - w / 2, b = x + w / 2, c = z - d / 2, f = z + d / 2, y = base + h;
        solid.quad(v(a, base, f), v(b, base, f), v(b, y, f), v(a, y, f), tint, 1, 1, 0.79);
        solid.quad(v(b, base, c), v(a, base, c), v(a, y, c), v(b, y, c), tint);
        solid.quad(v(b, base, f), v(b, base, c), v(b, y, c), v(b, y, f), tint);
        solid.quad(v(a, base, c), v(a, base, f), v(a, y, f), v(a, y, c), tint);
        solid.quad(v(a, y, f), v(b, y, f), v(b, y, c), v(a, y, c), tint);
    };
    return { v, box };
}

// The buffers can hold a whole survey. Upload just this view's packed
// instances, replacing any pending range from a pass that skipped the mesh.
export function updateInstances(attribute: InstancedBufferAttribute, count: number) {
    if (count === 0) return;
    attribute.clearUpdateRanges();
    attribute.addUpdateRange(0, attribute.itemSize * count);
    attribute.needsUpdate = true;
}

export function faceMaterial(map?: Texture, cutout = false) {
    return new MeshLambertMaterial({
        vertexColors: true, map: map ?? null, side: DoubleSide, alphaTest: cutout ? 0.42 : 0,
    });
}

// The static scenery is made from many small parts. Write the visible faces
// directly into one indexed mesh per material instead of drawing each plank.
export class Faces {
    positions: number[] = [];
    private colors: number[] = [];
    private texcoords: number[] = [];
    private indices: number[] = [];

    quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color,
        width: number | { span: number; inset: number } = 1, v: number | [number, number] = 1, base = 1,
        winding: 'front' | 'reverse' = 'front') {
        const start = this.positions.length / 3;
        for (const p of [a, b, c, d]) {
            this.positions.push(p.x, p.y, p.z);
            const shade = p === a || p === b ? base : 1;
            this.colors.push(tint.r * shade, tint.g * shade, tint.b * shade);
        }
        // A hip shortens the top edge. Keep the same tile size all the
        // way up the slope so the courses match across both triangles.
        const span = typeof width === 'number' ? width : width.span;
        const inset = typeof width === 'number' ? 0 : width.inset;
        const top = c === d ? span * c.clone().sub(a).dot(b.clone().sub(a)) / Math.max(a.distanceToSquared(b), 1e-8) :
            span - inset;
        const low = typeof v === 'number' ? 0 : v[0], high = typeof v === 'number' ? v : v[1];
        this.texcoords.push(0, low, span, low, top, high, inset, high);
        // The ordered corners anchor the texture and baked light. Only
        // reverse the triangles so shadow bias follows the outward normal.
        if (winding === 'reverse') this.indices.push(start, start + 2, start + 1, start, start + 3, start + 2);
        else this.indices.push(start, start + 1, start + 2, start, start + 2, start + 3);
    }

    beam(a: Vector3, b: Vector3, bottom: number, top: number, tint: Color, sides = 6, repeat = 1) {
        const axis = b.clone().sub(a).normalize();
        const right = new Vector3(0, 0, 1);
        if (Math.abs(axis.z) > 0.95) right.set(1, 0, 0);
        right.cross(axis).normalize();
        const edge = (i: number) => right.clone().applyAxisAngle(axis, Math.PI * 2 * i / sides);
        for (let i = 0; i < sides; i++) {
            const p = edge(i), q = edge(i + 1);
            this.quad(a.clone().addScaledVector(p, bottom), a.clone().addScaledVector(q, bottom),
                b.clone().addScaledVector(q, top), b.clone().addScaledVector(p, top),
                tint, 2 / sides, repeat, 0.78);
        }
    }

    geometry() {
        const geometry = new BufferGeometry();
        geometry.setAttribute('position', new Float32BufferAttribute(this.positions, 3));
        geometry.setAttribute('color', new Float32BufferAttribute(this.colors, 3));
        geometry.setAttribute('uv', new Float32BufferAttribute(this.texcoords, 2));
        geometry.setIndex(this.indices);
        geometry.computeVertexNormals();
        return geometry;
    }

    mesh(material = faceMaterial()) {
        const mesh = new Mesh(this.geometry(), material);
        mesh.castShadow = mesh.receiveShadow = true;
        return mesh;
    }
}
