import type { PlaceTile } from '../rendering/geometry.ts';
import type { Design, HistoricTablet } from './design.ts';
import { placeLine, typeset } from './lines.ts';
import { blockWidth, columnFour, paintedBlockCount, paintedDigits } from './pier-numerals.ts';
import { archiveTablet } from './archive-tablet.ts';
import { pillarPlate, stencilLine, vintageBoard } from './period-tablets.ts';
import { caravel } from './caravel.ts';
import { bleecker } from './bleecker.ts';
import { broadway } from './broadway.ts';
import { enamelBoard } from './walls/viaduct.ts';
import { stepInset, stepped, tabletFrame } from './tablets.ts';

// Measurements are relative to the same 16-unit capitals as the cut-tile
// alphabet. Keep the ends intact when the name gets longer than the original.
function size(tablet: Exclude<HistoricTablet, 'pillar' | 'mott' | 'inlaidSerif' | 'inlaidArrow'>, run: number, extra: number) {
    switch (tablet) {
        case 'stepped': return { width: run + 36, height: 40 + extra };
        case 'serifEnamel': case 'enamel': return { width: run + 12, height: 24 + extra };
        case 'stencil': return { width: Math.max(34, run + 10), height: 21 + extra };
        case 'painted': return { width: run + 6, height: 21 + extra };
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

export function historicTablet(tablet: HistoricTablet, design: Design, tile: PlaceTile) {
    if (tablet === 'pillar') return pillarPlate(design, tile);
    if (tablet === 'mott' || tablet === 'inlaidArrow' || tablet === 'inlaidSerif') {
        return archiveTablet(tablet, design, tile);
    }
    const board = tablet === 'serifEnamel' || tablet === 'enamel' || tablet === 'painted';
    // West End used serif ordinals. Most other plates squeezed sans
    // capitals onto a narrow pier. Keep the width independent of suffixes.
    const narrow = tablet === 'enamel';
    const numberPlate = narrow && !design.line2 && /^\d$/.test(design.text);
    const stretch = narrow ? 0.7 : 1;
    const ceramic = tablet !== 'panel' && tablet !== 'broadway';
    const serif = ceramic && !narrow && !['viaduct', 'stepped', 'painted', 'stencil'].includes(tablet);
    const ordinals = tablet === 'serifEnamel' && design.ordinals ? 'enamel' : design.ordinals;
    const line = (text: string) => tablet === 'stencil' && /^\d+$/.test(text)
        ? stencilLine(text) : typeset(text, serif ? 'dual' : 'irt', ceramic, ordinals);
    const first = line(design.text);
    const second = design.line2 ? line(design.line2) : undefined;
    const scale = design.layout === 'subtitle' ? 0.625 : 1;
    const extra = second ? 4 + 16 * scale : 0;
    const run = Math.max(first.width, (second?.width ?? 0) * scale);
    const measured = size(tablet, run * stretch, extra);
    const blocks = tablet === 'painted' && !second && /^\d+$/.test(design.text)
        && paintedBlockCount(measured.width) === first.letters.length;
    const inscription = blocks ? paintedDigits(first) : numberPlate && design.text === '4' ? columnFour : first;
    const width = blocks ? inscription.width : numberPlate ? blockWidth : measured.width;
    const height = blocks ? 18.5 : measured.height;
    if (tablet === 'stencil') tile([[0, 0], [width, 0], [width, height], [0, height]], 'field', 1);
    else if (board) vintageBoard(numberPlate ? 'number' : tablet, width, height, tile, measured.width);
    else if (tablet === 'bleecker') bleecker(width, height, tile);
    else if (tablet === 'panel' || tablet === 'broadway') broadway(width, height, tablet === 'panel', tile);
    else if (tablet === 'caravel') caravel(width, height, tile);
    else if (tablet === 'viaduct') enamelBoard(width, height, tile);
    else if (tablet === 'stepped') stepped(width, height, tile);
    else tabletFrame(tablet, width, height, tile);

    if (tablet !== 'panel') {
        const letter: PlaceTile = ceramic ? (polygon, material) => {
            if (material !== 'letter') return;
            if (narrow) tile(polygon.map(([x, y]) => [width / 2 + (x - width / 2) * stretch, y]), material, 1.65);
            else tile(polygon, material, tablet === 'painted' ? 1.5 : tablet === 'serifEnamel' ? 1.65 : 2);
        } : tile;
        const center = (height - extra) / 2;
        placeLine(inscription, width / 2, center, 1, letter);
        if (second) placeLine(second, width / 2, center + 12 + 8 * scale, scale, letter);
    }
    // A pair of directions can borrow the width of the sign. Resizing
    // a number plate must not add or drop columns of paintable tiles below.
    const beds = tablet === 'stepped' ? [
        { x: stepInset, y: 0, width: width - 2 * stepInset, height },
        { x: 0, y: stepInset, width, height: height - 2 * stepInset },
    ] : undefined;
    return { width, height, inset: 0, directionWidth: measured.width, beds };
}
