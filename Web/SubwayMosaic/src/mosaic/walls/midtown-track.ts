import { rectangle } from '../../rendering/geometry.ts';
import { repeatCaption } from './caption-bays.ts';
import { paintedWall, indSquare as p, type Wall, type WallContext, type WallSubject } from './geometry.ts';
import { stoneTop } from './stone.ts';
import { trackOpening } from './trackside.ts';

// The white field at 50 St stops at two different heights. Each pair
// of black squares sits halfway between two upright steel beams.
// https://www.nycsubway.org/perl/show?119054
function beams(context: WallContext) {
    const { sign, crop, tile } = context;
    const center = sign.x + sign.width / 2;
    const columns = Math.max(12, Math.ceil(sign.width / p) + 4);
    repeatCaption(context, { columns });
    const step = columns * p;
    const first = Math.floor((crop.x - center) / step - .5);
    const end = crop.y + crop.height;
    // Each length of steel keeps its endpoints when a wallpaper
    // exposes another part of the beam above or below the sign.
    const length = 16 * p;
    const top = sign.y + Math.floor((crop.y - sign.y) / length) * length;
    // The near side of the last flange can still show when the
    // center of the beam falls outside a high-resolution crop.
    const flange = .55 * p;
    for (let n = first; center + (n - .5) * step - flange < crop.x + crop.width; n++) {
        const x = center + n * step;
        const lower = sign.y + sign.height + (n % 3 === 0 ? 5 : 10) * p;
        const edge = x - step / 2;
        for (let y = lower; y < end; y += length) tile(rectangle(edge, y, step, length), '#1d1918', .2, paintedWall);
        for (let y = top; y < end; y += length) {
            tile(rectangle(edge - flange, y, 1.18 * p, length), '#100e0f', 1, 'plaster');
            tile(rectangle(edge - .49 * p, y, .86 * p, length), '#332c2a', 1.45, 'plaster');
            tile(rectangle(edge - .49 * p, y, .09 * p, length), '#544b46', 1.6, 'plaster');
        }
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
    const span = 16 * p;
    for (let i = Math.floor((crop.x - sign.x) / span); sign.x + i * span < crop.x + crop.width; i++) {
        for (let v = y; v < crop.y + crop.height; v += span) {
            tile(rectangle(sign.x + i * span, v, span, span), '#171417', 0, paintedWall);
        }
    }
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
