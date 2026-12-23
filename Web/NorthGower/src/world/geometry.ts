import { BufferGeometry, Color, Float32BufferAttribute, Mesh, MeshLambertMaterial, DoubleSide, Vector3, type Texture } from 'three';

// The static scenery is made from many small parts. Write the visible faces
// directly into one indexed mesh per material instead of drawing each plank.
export class Faces {
    positions: number[] = [];
    private colors: number[] = [];
    private texcoords: number[] = [];
    private indices: number[] = [];

    quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color, u = 1, v = 1, base = 1) {
        const start = this.positions.length / 3;
        for (const p of [a, b, c, d]) {
            this.positions.push(p.x, p.y, p.z);
            const shade = p === a || p === b ? base : 1;
            this.colors.push(tint.r * shade, tint.g * shade, tint.b * shade);
        }
        this.texcoords.push(0, 0, u, 0, u, v, 0, v);
        this.indices.push(start, start + 1, start + 2, start, start + 2, start + 3);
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

    mesh(map?: Texture) {
        const mesh = new Mesh(this.geometry(), new MeshLambertMaterial({
            vertexColors: true, map: map ?? null, side: DoubleSide,
        }));
        mesh.castShadow = mesh.receiveShadow = true;
        return mesh;
    }
}
