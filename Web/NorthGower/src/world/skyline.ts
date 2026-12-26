import { clamp, type Point } from './roads.ts';

// One 12 m sample per cell. The ground layer stores decimetres above
// 84 m. A second layer packs a crown height in metres and the fraction
// of the cell covered by vegetation. This layer never affects driving.
const count = 576;
const cells = count * count;
const stride = 12;
const centre = (count - 1) / 2;

export async function skyline(response: Response) {
    if (!response.ok || !response.body) throw new Error('Could not load the North Gower skyline.');
    const bytes = response.body.pipeThrough(new DecompressionStream('gzip'));
    const grid = new Uint8Array(await new Response(bytes).arrayBuffer());
    if (grid.length !== cells * 2) throw new Error('Unexpected size for the North Gower skyline.');
    const coordinate = (n: number) => clamp(Math.round(n / stride + centre), 0, count - 1);
    const ground = (p: Point) => 84 + 0.1 * grid[coordinate(p.z) * count + coordinate(p.x)];
    const woods = [];
    for (let i = 0; i < cells; i++) {
        const peak = grid[cells + i];
        if (peak === 0) continue;
        const x = (i % count - centre) * stride, z = (Math.floor(i / count) - centre) * stride;
        woods.push({ x, z, height: peak & 31, coverage: (peak >> 5) / 7 });
    }
    return { ground, woods, heights: grid.subarray(0, cells) };
}

export type Skyline = Awaited<ReturnType<typeof skyline>>;
