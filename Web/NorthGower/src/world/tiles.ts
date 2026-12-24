import { Group, Mesh, type MeshLambertMaterial, type Texture } from 'three';
import type { Fixture } from './streetLights.ts';
import { faceMaterial, Faces } from './geometry.ts';
import { viewLayer } from './layers.ts';
import { distance, type Point } from './roads.ts';

type PrepareMesh = (mesh: ReturnType<Faces['mesh']>) => void;
type Finish = (material: MeshLambertMaterial) => PrepareMesh | void;
interface Surface {
    material: MeshLambertMaterial;
    prepare: PrepareMesh | void;
}

// A tile set has a fixed palette. Sharing each finish lets Three group
// neighbouring blocks without uploading the lights for every material.
// Geometry attributes and visibility layers still belong to each mesh.
function palette(finish?: Finish) {
    const opaque = new Map<Texture | undefined, Surface>();
    const masks = new Map<Texture | undefined, Surface>();
    return (map: Texture | undefined, cutout: boolean) => {
        const entries = cutout ? masks : opaque;
        let surface = entries.get(map);
        if (!surface) {
            const material = faceMaterial(map, cutout);
            surface = { material, prepare: finish?.(material) };
            entries.set(map, surface);
        }
        return surface;
    };
}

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
    finish?: Finish, skyline?: (site: T, faces: Faces) => void,
) {
    const group = new Group();
    const fixtures = new Set<Fixture>();
    const materials = palette(finish);
    // A long block of close details like culvert stones is visible
    // across several lots. Keep its diagonal within the loading range.
    const length = Math.min(94, Math.floor(radius * 0.7));
    const blocks: (Point & { items: T[]; loaded?: { geometry: Group; fixtures: Fixture[] }; distant?: Mesh })[] = spatialBlocks(sites, length);
    // A single low-detail mesh keeps the block on the horizon until
    // we have its full set of materials. Never display both at once.
    if (skyline) {
        const distant = faceMaterial();
        for (const block of blocks) {
            const faces = new Faces();
            for (const item of block.items) skyline(item, faces);
            if (faces.positions.length === 0) continue;
            const mesh = faces.mesh(distant);
            mesh.castShadow = mesh.receiveShadow = false;
            mesh.layers.set(viewLayer);
            block.distant = mesh;
            group.add(mesh);
        }
    }
    function assemble(items: T[]) {
        const batch = new Batch(materials);
        for (const item of items) build(item, batch);
        return { geometry: batch.group(), fixtures: batch.fixtures };
    }

    let last = { x: Infinity, z: Infinity };
    return {
        group, fixtures,
        // The offline scene writer walks one block at a time without
        // moving the player or changing the live cache's eviction order.
        *blocks() {
            for (const { x, z, items, distant } of blocks) {
                yield { x, z, radius, distant, ...assemble(items) };
            }
        },
        follow(p: Point) {
            if (distance(last, p) < 12) return;
            last = { x: p.x, z: p.z };
            for (const block of blocks) {
                const d = distance(p, block);
                if (d < radius && !block.loaded) {
                    block.loaded = assemble(block.items);
                    for (const site of block.loaded.fixtures) fixtures.add(site);
                    group.add(block.loaded.geometry);
                }
                if (block.loaded && d > radius + Math.min(length, 72)) {
                    for (const mesh of block.loaded.geometry.children) {
                        if (mesh instanceof Mesh) (mesh as Mesh).geometry.dispose();
                    }
                    for (const site of block.loaded.fixtures) fixtures.delete(site);
                    group.remove(block.loaded.geometry);
                    block.loaded = undefined;
                }
                if (block.distant) block.distant.visible = !block.loaded;
            }
        },
    };
}

export class Batch {
    readonly fixtures: Fixture[] = [];
    private readonly faces = new Map<Surface, Faces>();
    private readonly materials: ReturnType<typeof palette>;

    constructor(materials = palette()) {
        this.materials = materials;
    }

    surface(map?: Texture, cutout = false) {
        const surface = this.materials(map, cutout);
        const faces = this.faces.get(surface) ?? new Faces();
        this.faces.set(surface, faces);
        return faces;
    }

    group() {
        const group = new Group();
        for (const [{ material, prepare }, faces] of this.faces) {
            if (!faces.positions.length) continue;
            const mesh = faces.mesh(material);
            if (prepare) prepare(mesh);
            group.add(mesh);
        }
        return group;
    }
}
