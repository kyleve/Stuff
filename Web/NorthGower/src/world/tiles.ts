import { Group, Mesh, type Texture } from 'three';
import { Faces } from './geometry.ts';
import { viewLayer } from './layers.ts';
import { distance, type Point } from './roads.ts';

type Prepare = (mesh: ReturnType<Faces['mesh']>) => void;

export function spatialBlocks<T extends Point>(sites: T[], length: number) {
    const blocks = new Map<string, Point & { items: T[] }>();
    for (const site of sites) {
        const x = Math.round(site.x / length) * length;
        const z = Math.round(site.z / length) * length;
        const id = x + ',' + z;
        const block = blocks.get(id) ?? { x, z, items: [] };
        block.items.push(site);
        blocks.set(id, block);
    }
    return Array.from(blocks.values());
}

// Build the nearby streets in blocks. A second, wider radius for eviction
// avoids rebuilding the same block while driving back and forth at its edge.
export function tiles<T extends Point>(
    sites: T[], radius: number, build: (site: T, batch: Batch) => void,
    prepare?: Prepare, skyline?: (site: T, faces: Faces) => void,
) {
    const group = new Group();
    // A long block of close details like culvert stones is visible
    // across several lots. Keep its diagonal within the loading range.
    const length = Math.min(94, Math.floor(radius * 0.7));
    const blocks: (Point & { items: T[]; geometry?: Group; distant?: Mesh })[] = spatialBlocks(sites, length);
    // A single low-detail mesh keeps the block on the horizon until
    // we have its full set of materials. Never display both at once.
    if (skyline) for (const block of blocks) {
        const faces = new Faces();
        for (const item of block.items) skyline(item, faces);
        if (faces.positions.length === 0) continue;
        const mesh = faces.mesh();
        mesh.castShadow = mesh.receiveShadow = false;
        mesh.layers.set(viewLayer);
        block.distant = mesh;
        group.add(mesh);
    }
    let last = { x: Infinity, z: Infinity };
    return {
        group,
        follow(p: Point) {
            if (distance(last, p) < 12) return;
            last = { x: p.x, z: p.z };
            for (const block of blocks) {
                const d = distance(p, block);
                if (d < radius && !block.geometry) {
                    const batch = new Batch();
                    for (const item of block.items) build(item, batch);
                    block.geometry = batch.group(prepare);
                    group.add(block.geometry);
                }
                if (block.geometry && d > radius + Math.min(length, 72)) {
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
                if (block.distant) block.distant.visible = !block.geometry;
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

    group(prepare?: Prepare) {
        const group = new Group();
        for (const [map, faces] of this.faces) {
            if (!faces.positions.length) continue;
            const mesh = faces.mesh(map);
            if (map && this.cutouts.has(map)) mesh.material.alphaTest = 0.42;
            prepare?.(mesh);
            group.add(mesh);
        }
        return group;
    }
}
