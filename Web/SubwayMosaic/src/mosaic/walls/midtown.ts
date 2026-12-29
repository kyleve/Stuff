import { rectangle, type Point, type Polygon } from '../../rendering/geometry.ts';
import type { Design } from '../design.ts';
import { localPlatform } from './eighth.ts';
import { indSquare as pitch, type Wall, type WallContext, type WallSubject } from './geometry.ts';
import type { MidtownWall } from './midtown-catalog.ts';
import { midtownTrack } from './midtown-track.ts';
import { chelseaWall, gatedWall } from './chelsea.ts';
import { miniature } from './miniature.ts';
import { stoneBase } from './stone.ts';

// Two painted steel doors and their conduits abut the 52 Street tablet.
// https://www.nycsubway.org/perl/show?87964
function cabinets({ crop, sign, tile }: WallContext) {
    const world = (shape: Polygon) => shape.map(([x, y]): Point => [sign.x + x * pitch, sign.y + y * pitch]);
    const metal = (shape: Polygon, color: string, level: number) => tile(world(shape), color, level, 'plaster');
    const panel = (x: number, y: number, w: number, h: number, color: string, level: number) =>
        metal(rectangle(x, y, w, h), color, level);

    const top = Math.min(-2, (crop.y - sign.y) / pitch);
    const left = Math.min(-5, (crop.x - sign.x) / pitch);
    // The lower conduit rounds the corner under the two doors.
    const elbow = (r: number) => Array.from({ length: 13 }, (_, i): Point => {
        const a = i * Math.PI / 24;
        return [-3.46 + r * Math.cos(a), 8.65 + r * Math.sin(a)];
    });
    function conduit(offset: number, w: number, color: string, z: number) {
        // The irregular cuts at the ends also set the slope of
        // the pipe. Keep each length anchored to its elbow.
        const run = 12;
        for (let y = 8.65; y > top; y -= run) panel(-2.46 + offset, y - run, w, run, color, z);
        metal([...elbow(1 + offset), ...elbow(1 + offset + w).reverse()], color, z);
        for (let x = -3.46; x > left; x -= run) panel(x - run, 9.65 + offset, run, w, color, z);
        for (let y = 1.2; y > top; y -= run) panel(-.8 + offset, y - run, w, run, color, z);
        panel(-1.78, 1 + offset, 1 + w, w, color, z);
        panel(-1.78 + offset, 1, w, 1.6, color, z);
    }
    conduit(0, .31, '#493e35', .4);
    conduit(.026, .235, '#938c7e', .6);
    conduit(.09, .092, '#d7d1bf', .75);
    for (const at of [-2.48, -.85]) panel(at, -.2, .4, .14, '#594d3f', .84);
    panel(-2, 1.5, .74, 1.25, '#420a09', 1);
    panel(-1.95, 1.51, .6, 1.2, '#8e1f16', 1.2);
    panel(-4.62, 2.97, 4.47, 4.35, '#524840', .85);
    panel(-4.7, 2.8, 4.42, 4.27, '#807764', 1.4);
    panel(-4.67, 2.81, 4.32, 4.14, '#d5cbb7', 1.55);
    for (const side of [0, 1]) {
        const x = -4.6 + side * 2.12;
        panel(x, 2.9, 2.1, 4, '#71695b', 1.65);
        panel(x + .02, 2.92, 2.04, 3.92, side ? '#b2a68e' : '#b7ab95', 1.8);
        panel(x + .82, 3.49, .51, .18, '#57504a', 1.88);
        panel(x + .87, 3.52, .42, .13, '#b2ac9c', 1.95);
        for (const h of [3.2, 6.2]) {
            panel(x + side * 2, h, .12, .38, '#736e63', 2);
            panel(x + side * 2, h + .02, .06, .32, '#d4cfbf', 2.1);
        }
        const handle = x + (side ? .18 : 1.69);
        panel(handle, 4.7, .16, .52, '#373536', 1.9);
        panel(handle + .02, 4.78, .077, .37, '#a6a19a', 2);
    }
}

export function midtownWall(id: MidtownWall, design: Design, subject: WallSubject): Wall {
    if (id === 'chelsea') return chelseaWall(subject);
    if (id === 'chelseaGate') return gatedWall(subject);
    if (id === 'midtownTile') return localPlatform(subject);
    if (id === 'fiftyTrack' || id === 'fourteenBand') return midtownTrack(id, subject);
    const { sign, bounds } = subject;
    const mezzanine = id === 'mezzanine14' || id === 'mini14';
    const margin = id === 'fiftyJunction' ? 5 * pitch : 0;
    const top = mezzanine ? sign.y - 2.5 * pitch : bounds.y;
    const extra = id === 'mini14' || id === 'mini23' ? 1 : id === 'fiftyPatch' ? 2 : 0;
    const bottom = Math.max(bounds.y + bounds.height, sign.y + sign.height + extra * pitch);
    return {
        grid: 'square', pitch, area: { x: bounds.x - margin, y: top, width: bounds.width + margin, height: bottom - top },
        draw(context) {
            const { crop, tile } = context;
            stoneBase(context, pitch);
            if (mezzanine) {
                const first = Math.floor((crop.x - sign.x) / pitch);
                for (let i = first; sign.x + i * pitch < crop.x + crop.width; i++) {
                    const x = sign.x + i * pitch;
                    for (const y of [top, top + pitch]) tile(rectangle(x, y, pitch, pitch), '#b37012', 0, 'glazed');
                }
            }
            if (id === 'mini14' || id === 'mini23') miniature(context, design, mezzanine);
            if (id === 'fiftyJunction') cabinets(context);
            if (id === 'fiftyPatch') {
                const x = sign.x + Math.round(sign.width / (2 * pitch) - 3) * pitch;
                for (let i = 0; i < 6; i++) {
                    tile(rectangle(x + i * pitch, sign.y + sign.height + pitch, pitch, pitch), '#e9e7dc');
                }
            }
        },
    };
}
