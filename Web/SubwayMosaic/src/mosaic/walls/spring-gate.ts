import { rectangle, type Polygon } from '../../rendering/geometry.ts';
import { cutColumns } from '../ind/grid.ts';
import { ironGate } from './iron-gate.ts';
import { indSquare as pitch, type WallContext } from './geometry.ts';
import { roundSockets } from './stone.ts';
import type { Projection } from './perspective.ts';

// Looking through the bars we see the return at the left jamb. Set
// the rear wall back four courses, using the platform's vanishing
// point for the lintel, the stone threshold and the two sides.
function passage({ tile }: WallContext, { middle, project }: Projection, x: number, height: number) {
    const right = (x - middle) / pitch - .4;
    const left = right - 9.1;
    const h = height + .42;
    const near = (u: number, v: number) => project(left + u, v, 0);
    const back = (u: number, v: number) => project(left + u, v, -4.5);
    // A wider tablet puts the opening farther from the vanishing
    // point. Clip even the rear door at the front jamb.
    const panel = (points: Polygon, color: string, z: number) =>
        cutColumns(points, x - 9.5 * pitch, x - .4 * pitch, shape => tile(shape, color, z, 'plaster'));
    const bottom = back(0, 0), top = back(0, h);
    const end = (v: number) => back(9.1, v);
    panel([top, end(h), end(0), bottom], '#b2b092', -.8);
    panel([near(0, h), top, bottom, near(0, 0)], '#dbd5a6', -.77);
    panel([near(0, h), near(9.1, h), end(h), top], '#fffff7', -.74);
    panel([top, end(h), end(h - .76), back(0, h - .76)], '#fffdeb', -.69);
    panel([back(0, 2), end(2), end(0), bottom], '#605643', -.63);
    panel([bottom, end(0), near(9.1, 0), near(0, 0)], '#6e6149', -.57);
    panel([back(5.47, h - 1.05), end(h - 1.05), end(0), back(5.47, 0)], '#876e46', -.51);
    panel([back(5.17, h - .93), end(h - .93), end(h - 1.34), back(5.33, h - 1.34)], '#f2f0cf', -.47);
    panel([back(5.33, h - 1.34), back(5.66, h - 1.34), back(5.66, 0), back(5.33, 0)], '#e2d99a', -.4);
}

// The 2009 view locates the gatepost and both hinges. Looking down
// the platform in 2018 reveals the bars and the illuminated return.
// https://www.nycsubway.org/perl/show?99850
// https://commons.wikimedia.org/wiki/File:Spring_St_IND_td_(2018-11-15)_18_-_Underpass.jpg
export function springGate(context: WallContext, paving: number, view: Projection) {
    const { sign, bounds, crop, tile } = context;
    const center = sign.x + sign.width / 2;
    roundSockets(context, pitch, paving, center - 12.4 * pitch, -1);
    roundSockets(context, pitch, paving, center + .6 * pitch, 1);
    // The gate must clear both the small plaque and the longest exit.
    const right = sign.x + Math.min(-10, Math.floor((bounds.x - sign.x) / pitch) - 2) * pitch;
    if (right + 1.08 * pitch < crop.x) return;
    const bottom = (paving - sign.y) / pitch;
    const panel = (u: number, v: number, w: number, h: number) =>
        rectangle(right + u * pitch, sign.y + v * pitch, w * pitch, h * pitch);
    const metal = (u: number, v: number, w: number, h: number, color: string, z: number) =>
        tile(panel(u, v, w, h), color, z, 'plaster');

    metal(-9.8, -1, 9.8, bottom + 1, '#24221b', -.9);
    passage(context, view, right, bottom);
    ironGate(context, right, bottom);
    metal(-10.55, 8.26, 1.09, 1.6, '#1b191b', 1.72);
    metal(-10.49, 8.36, .77, 1.37, '#312b29', 1.83);
}
