import { deckAt } from './bridges.ts';
import { clamp, type Point } from './roads.ts';

export type Elevation = (p: Point) => number;

// The survey covers the playable area plus a margin. Each row starts
// with centimetres above 90 m, then signed changes for each metre east.
export async function terrain(response: Response) {
    const span = 1792;
    const width = span * 2 + 1;
    if (!response.ok || !response.body) throw new Error('Could not load the North Gower terrain.');
    const bytes = response.body.pipeThrough(new DecompressionStream('gzip'));
    const grid = new Int16Array(await new Response(bytes).arrayBuffer());
    if (grid.length !== width * width) throw new Error('Unexpected size for the North Gower survey.');
    for (let start = 0; start < grid.length; start += width) {
        for (let i = start + 1; i < start + width; i++) grid[i] += grid[i - 1];
    }
    const earth: Elevation = p => {
        const u = clamp(p.x + span, 0, width - 1);
        const v = clamp(p.z + span, 0, width - 1);
        const x = Math.min(width - 2, Math.floor(u)), z = Math.min(width - 2, Math.floor(v));
        const i = z * width + x;
        const a = u - x, b = v - z;
        // Match the ground mesh's SW–NE diagonal, including on steep ditch banks.
        const cm = a + b <= 1
            ? grid[i] * (1 - a - b) + grid[i + 1] * a + grid[i + width] * b
            : grid[i + width + 1] * (a + b - 1) + grid[i + 1] * (1 - b) + grid[i + width] * (1 - a);
        return 90 + cm / 100;
    };
    // The bare earth can now continue beneath a bridge. The car, walkways
    // and camera share the top surface, including the road crown.
    const surface: Elevation = p => deckAt(p) ?? earth(p);
    return { earth, surface, grid };
}
