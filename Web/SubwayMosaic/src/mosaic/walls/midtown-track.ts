import { rectangle } from '../../rendering/geometry.ts';
import { firedNumber } from './eighth-marker.ts';
import { indSquare as p, type Wall, type WallContext, type WallSubject } from './geometry.ts';
import { stoneTop } from './stone.ts';
import { trackOpening } from './trackside.ts';

// The white field at 50 St stops at two different heights. Each pair
// of black squares sits halfway between two upright steel beams.
// https://www.nycsubway.org/perl/show?119054
function beams(context: WallContext) {
    const { sign, crop, tile, text } = context;
    const center = sign.x + sign.width / 2;
    const step = Math.max(12, Math.ceil(sign.width / p) + 4) * p;
    const first = Math.floor((crop.x - center) / step - .5);
    const end = crop.y + crop.height;
    for (let n = first; center + (n - .5) * step < crop.x + crop.width; n++) {
        const x = center + n * step;
        if (n && sign.height === p && /^\d+$/.test(text)) firedNumber(context, text, x, sign.y);
        const lower = sign.y + sign.height + (n % 3 === 0 ? 5 : 10) * p;
        const edge = x - step / 2;
        if (lower < end) tile(rectangle(edge, lower, step, end - lower), '#1d1918', .2, 'plaster');
        tile(rectangle(edge - .55 * p, crop.y, 1.18 * p, crop.height), '#100e0f', 1, 'plaster');
        tile(rectangle(edge - .49 * p, crop.y, .86 * p, crop.height), '#332c2a', 1.45, 'plaster');
        tile(rectangle(edge - .49 * p, crop.y, .09 * p, crop.height), '#544b46', 1.6, 'plaster');
    }
}

// Above the 14 St stripe, the long wall tiles stand on end. At the
// base, red and white diagonals continue through the recessed bays.
// https://www.nycsubway.org/perl/show?638
function fourteenth(context: WallContext) {
    const { sign, crop, tile, white } = context;
    const first = Math.floor((crop.x - sign.x) / p);
    for (let i = first; sign.x + i * p < crop.x + crop.width; i++) {
        const x = sign.x + i * p;
        for (let j = 0; j < 3; j++) {
            tile(rectangle(x, sign.y + (j - 4) * p, p, p), j === 1 ? '#d79521' : '#b97416', 0, 'glazed');
        }
        const edge = sign.y - 5 * p;
        const offset = i % 2 ? p : 0;
        if (offset) tile(rectangle(x, edge - offset, p, offset), white);
        for (let y = edge - offset; y > crop.y; y -= 2 * p) tile(rectangle(x, y - 2 * p, p, 2 * p), white);
    }
    trackOpening(context, true);
    const y = stoneTop(context, p);
    if (y >= crop.y + crop.height) return;
    tile(rectangle(crop.x, y, crop.width, crop.y + crop.height - y), '#171417', 0, 'plaster');
    for (let i = first - 2; sign.x + i * p < crop.x + crop.width; i++) {
        const x = sign.x + i * p;
        tile([[x, y + 2 * p], [x + p, y], [x + 2 * p, y], [x + p, y + 2 * p]],
            i % 2 ? '#a71917' : '#e0d9c8', .15, 'plaster');
    }
}

export function midtownTrack(id: 'fourteenBand' | 'fiftyTrack', { bounds, sign }: WallSubject): Wall {
    const amber = id === 'fourteenBand';
    const margin = (amber ? 15 : 9) * p;
    const top = sign.y - (amber ? 5 : 4) * p;
    const end = bounds.y + bounds.height + (amber ? 5 : 6) * p;
    return {
        grid: 'square', pitch: p, area: { x: bounds.x - margin, y: top, width: bounds.width + margin * 2, height: end - top },
        draw: amber ? fourteenth : beams,
    };
}
