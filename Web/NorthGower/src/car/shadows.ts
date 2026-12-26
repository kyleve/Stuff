import { BufferGeometry, DoubleSide, Float32BufferAttribute, Group, Mesh, MeshBasicMaterial } from 'three';

// The wheel bolts, tread cuts and chrome beads are much smaller than a
// shadow texel. Collapse nearby vertices for the depth pass only, keeping
// one silhouette per moving pivot so the wheels, lights and body can turn.
export function castShadows(group: Group, layer: number) {
    const perMetre = 36;
    const cells = new Map<number, number>();
    const vertices: number[] = [], triangles: number[] = [];
    function append(shape: BufferGeometry) {
        const p = shape.getAttribute('position');
        const ids = new Uint32Array(p.count);
        for (let i = 0; i < p.count; i++) {
            const x = p.getX(i), y = p.getY(i), z = p.getZ(i);
            // Ten bits per axis keep even a full 75-foot car within one row.
            const row = Math.round(x * perMetre) * 1024 + Math.round(y * perMetre);
            const key = row * 1024 + Math.round(z * perMetre);
            let id = cells.get(key);
            if (id === undefined) {
                id = vertices.length / 3;
                cells.set(key, id);
                vertices.push(x, y, z);
            }
            ids[i] = id;
        }
        const index = shape.index!;
        for (let i = 0; i < index.count; i += 3) {
            const a = ids[index.getX(i)], b = ids[index.getX(i + 1)], c = ids[index.getX(i + 2)];
            if (a !== b && a !== c && b !== c) triangles.push(a, b, c);
        }
    }
    // The weld step bakes every opaque mesh into its pivot's local space.
    for (const part of group.children) {
        if (part instanceof Group) castShadows(part as Group, layer);
        if (!(part instanceof Mesh) || !part.castShadow) continue;
        append((part as Mesh<BufferGeometry>).geometry);
        part.castShadow = false;
    }
    if (!triangles.length) return;
    const geometry = new BufferGeometry();
    geometry.setAttribute('position', new Float32BufferAttribute(vertices, 3));
    geometry.setIndex(triangles);
    const shape = new Mesh(geometry, new MeshBasicMaterial({ side: DoubleSide }));
    shape.layers.set(layer);
    shape.castShadow = true;
    group.add(shape);
}
