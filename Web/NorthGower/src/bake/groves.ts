import { Mesh } from 'three';
import type { localCanopies } from '../world/canopies.ts';
import type { trees } from '../world/neighbourhood.ts';
import { Archive, type GeometryWriter } from './geometry.ts';

// At street level the measured crowns take over from the seven generic
// silhouettes. The leaf transforms also position bare twigs in winter.
export async function groves(writer: GeometryWriter, canopy: ReturnType<typeof localCanopies>) {
    const { trunk, limb, conifer, broad, bare, bark, maple, fir } = canopy.models;
    const templates = {
        trunks: await writer.write([{ mesh: new Mesh(trunk, bark), role: 'trunk' }]),
        limbs: await writer.write([{ mesh: new Mesh(limb, bark), role: 'trunk' }]),
        leaves: await writer.write([{ mesh: new Mesh(broad, maple), role: 'maple' }]),
        needles: await writer.write([{ mesh: new Mesh(conifer, fir), role: 'spruce' }]),
        twigs: await writer.write([{ mesh: new Mesh(bare, bark), role: 'trunk' }]),
    };
    const owners = new Map<typeof trees[number], number>();
    const branches = new Archive();
    const blocks = [];
    for (const { x, z, items, batch } of canopy.blocks()) {
        for (const { tree } of items) owners.set(tree, blocks.length);
        const groups = [];
        for (const [name, instances] of Object.entries(batch)) {
            if (!instances.locations.length) continue;
            const records = new Float32Array(instances.locations.length * 20);
            for (const [i, { placement, colour }] of instances.locations.entries()) {
                placement.toArray(records, i * 20);
                colour.toArray(records, i * 20 + 16);
                records[i * 20 + 19] = 1;
            }
            groups.push({ name, data: await branches.append(records.buffer) });
        }
        blocks.push({ x, z, groups });
    }
    return { canopies: { templates, blocks }, branches, owners };
}
