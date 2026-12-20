import type { PlaceTile } from '../rendering/geometry.ts';
import type { Design, Tablet } from './design.ts';
import { placeLine, typeset } from './lines.ts';
import { caravel } from './caravel.ts';
import { bleecker } from './bleecker.ts';
import { broadway } from './broadway.ts';
import { enamelBoard } from './walls/viaduct.ts';
import { stepped, tabletFrame } from './tablets.ts';

// Measurements are relative to the same 16-unit capitals as the cut-tile
// alphabet. Keep the ends intact when the name gets longer than the original.
function size(tablet: Tablet, run: number, extra: number) {
    switch (tablet) {
        case 'stepped': return { width: run + 36, height: 40 + extra };
        case 'caravel': return { width: run + 66, height: 50 + extra };
        case 'viaduct': return { width: run + 26, height: 32 + extra };
        case 'panel': return { width: 204, height: 116 };
        case 'broadway': return { width: Math.ceil(run + 54), height: 66 + extra };
        case 'astor': return { width: run + 30, height: 44 + extra };
        case 'union': return { width: run + 70, height: 66 + extra };
        case 'city': return { width: run + 64, height: 56 + extra };
        case 'bleecker': {
            const height = extra ? 116 : 66;
            return { width: Math.max(1.38 * height, Math.min(1.68 * (run + 3), run + 0.77 * height)), height };
        }
    }
}

export function historicTablet(tablet: Tablet, design: Design, tile: PlaceTile) {
    const ceramic = tablet !== 'panel' && tablet !== 'broadway';
    const line = (text: string) => typeset(text, ceramic && tablet !== 'viaduct' && tablet !== 'stepped' ? 'dual' : 'irt', ceramic, design.ordinals);
    const first = line(design.text);
    const second = design.line2 ? line(design.line2) : undefined;
    const scale = design.layout === 'subtitle' ? 0.625 : 1;
    const extra = second ? 4 + 16 * scale : 0;
    const run = Math.max(first.width, (second?.width ?? 0) * scale);
    const { width, height } = size(tablet, run, extra);
    if (tablet === 'bleecker') bleecker(width, height, tile);
    else if (tablet === 'panel' || tablet === 'broadway') broadway(width, height, tablet === 'panel', tile);
    else if (tablet === 'caravel') caravel(width, height, tile);
    else if (tablet === 'viaduct') enamelBoard(width, height, tile);
    else if (tablet === 'stepped') stepped(width, height, tile);
    else tabletFrame(tablet, width, height, tile);

    if (tablet !== 'panel') {
        const letter: PlaceTile = ceramic ? (polygon, material) => {
            if (material === 'letter') tile(polygon, material, 2);
        } : tile;
        const center = (height - extra) / 2;
        placeLine(first, width / 2, center, 1, letter);
        if (second) placeLine(second, width / 2, center + 12 + 8 * scale, scale, letter);
    }
    return { width, height, inset: 0 };
}
