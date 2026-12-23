import { Group, Mesh, type Texture } from 'three';
import { Faces } from './geometry.ts';
import { distance, type Point } from './roads.ts';

// Build the nearby streets in blocks. A second, wider radius for eviction
// avoids rebuilding the same block while driving back and forth at its edge.
export function tiles<T extends Point>(sites: T[], radius: number, build: (site: T, batch: Batch) => void) {
    const group = new Group();
    const blocks = new Map<string, Point & { items: T[]; geometry?: Group }>();
    const length = 94;
    for (const site of sites) {
        const x = Math.round(site.x / length) * length;
        const z = Math.round(site.z / length) * length;
        const id = x + ',' + z;
        const block = blocks.get(id) ?? { x, z, items: [] };
        block.items.push(site);
        blocks.set(id, block);
    }
    let last = { x: Infinity, z: Infinity };
    return {
        group,
        follow(p: Point) {
            if (distance(last, p) < 12) return;
            last = { x: p.x, z: p.z };
            for (const block of blocks.values()) {
                const d = distance(p, block);
                if (d < radius && !block.geometry) {
                    const batch = new Batch();
                    for (const item of block.items) build(item, batch);
                    block.geometry = batch.group();
                    group.add(block.geometry);
                }
                if (block.geometry && d > radius + 72) {
                    for (const mesh of block.geometry.children) {
                        if (mesh instanceof Mesh) {
                            const surface = mesh as Mesh;
                            surface.geometry.dispose();
                            if (!Array.isArray(surface.material)) surface.material.dispose();
                        }
                    }
                    group.remove(block.geometry);
                    block.geometry = undefined;
                }
            }
        },
    };
}

export class Batch {
    private faces = new Map<Texture | undefined, Faces>();
    private cutouts = new Set<Texture>();

    surface(map?: Texture, cutout = false) {
        const faces = this.faces.get(map) ?? new Faces();
        this.faces.set(map, faces);
        if (cutout && map) this.cutouts.add(map);
        return faces;
    }

    group() {
        const group = new Group();
        for (const [map, faces] of this.faces) {
            if (!faces.positions.length) continue;
            const mesh = faces.mesh(map);
            if (map && this.cutouts.has(map)) mesh.material.alphaTest = 0.42;
            group.add(mesh);
        }
        return group;
    }
}
