import { random, type Point } from '../../rendering/geometry.ts';
import { noise } from '../../rendering/noise.ts';
import { indSquare as pitch, type WallContext, type WallSubject } from './geometry.ts';
import { platformView, type Projection } from './perspective.ts';

const nearRail = 20.8;
const foot = .81;

// Measure once for both framing and drawing. Include the entire
// foot of the near rail. A taller frame reveals the platform edge.
export function trackBed(subject: WallSubject, skirt: number, rails: 'wet' | 'dry') {
    const floor = skirt + 11.6 * pitch;
    const view = platformView(subject, floor, pitch, { distance: 36.5, paving: '#8b7760' });
    return {
        floor, bottom: view.project(0, 0, nearRail + foot)[1],
        draw: (context: WallContext) => drawBed(context, view, rails),
    };
}

// The dark cover in front of the signal stands higher than the two
// running rails. Use the views along the tracks to extend the close
// photograph into portrait frames. The distances are estimates.
// https://commons.wikimedia.org/wiki/File:West_4th_St_td_(2018-03-22)_03.jpg
// https://commons.wikimedia.org/wiki/File:West_4th_Street_Station_View_013.jpg
// https://commons.wikimedia.org/wiki/File:NYC,_W4_St_2.jpg
function drawBed({ tile, crop }: WallContext, view: Projection, rails: 'wet' | 'dry') {
    const { project, middle, distance, paving } = view;
    const end = crop.y + crop.height;
    if (project(0, 3.02, 1.6)[1] > end) return;

    // Bound the visible part of each row back on the wall plane.
    // Keep whole lengths of rail so changing margins cannot move a joint.
    const left = (crop.x - middle) / pitch;
    const right = left + crop.width / pitch;
    function row(z: number, width: number, draw: (x: number, i: number) => void) {
        const scale = 1 - z / distance;
        const first = Math.floor(left * scale / width);
        for (let i = first; i * width < right * scale; i++) draw(i * width, i);
    }
    function strip(z: number, h: number, near: number, high: number, color: string, level: number) {
        if (project(0, h, z)[1] > end) return;
        row(z, 42, x => {
            tile([project(x, h, z), project(x + 42, h, z), project(x + 42, high, near), project(x, high, near)],
                color, level, 'plaster');
        });
    }
    const edge = 30.6;
    strip(0, 0, edge, 0, '#28211f', .02);
    strip(1.6, 3.02, 3.87, 3.02, '#352a24', .64);
    strip(3.87, 3.02, 3.87, 2.89, '#504039', .69);
    strip(3.87, 2.89, 3.87, 0, '#141016', .56);
    strip(3.87, 1.28, 3.87, .93, '#292225', .59);
    strip(4.08, 0, 5.83, 0, '#100e12', .04);

    // The ties stop short of the drainage channel. In the lower
    // station, standing water picks up the overhead fixtures.
    // https://commons.wikimedia.org/wiki/File:West_4th_Street_Station_View_010.jpg
    strip(11.32, 0, 17.17, 0, '#1c1918', .01);
    if (rails === 'wet' && project(0, 0, 10.9)[1] < end) {
        row(10.9, 9, x => {
            for (const [z, span, color] of [[14, 5.45, '#332e29'], [13.68, 3.8, '#463e34'],
                [13.31, 2.53, '#5b554e'], [13, 1.61, '#666054'], [12.36, .72, '#6f685c']] as const) {
                const bank = (side: number) => Array.from({ length: 73 }, (_, j) => {
                    const u = x + j / 8;
                    const wave = .73 * noise(u * .52, side * z) + .51 * noise(u * 2.2, 7 * z);
                    return project(u, 0, z + side * (.41 + wave * .24) * span);
                });
                tile([...bank(-1), ...bank(1).reverse()], color, .03, 'plaster');
            }
        });
    }
    for (const z of [7.26, nearRail]) {
        // The far tips of the ties can enter a portrait before the
        // rail head. Test the farthest depth at the greatest height.
        const far = z - 3.6;
        if (project(0, 2, far)[1] > end) break;
        const board = (x: number, w: number, start: number, span: number, h: number, color: string, level: number) => {
            const a = z + start, b = a + span;
            tile([project(x, h, a), project(x + w, h, a), project(x + w, h, b), project(x, h, b)], color, level, 'plaster');
        };
        row(far, 5.1, (x, i) => {
            const roll = random(i * 199 + 731);
            const a = x + .16 * roll();
            board(a - .14, 2.7, -3.42, 7.21, 0, '#120f13', .05);
            board(a, 2.17, -3.36, 6.87, .37, roll() < .5 ? '#312925' : '#352e29', .31);
            board(a, .14, -3.36, 6.87, .39, '#43362d', .36);
            board(a + .08, 2, -1.84, 3.73, .43, '#1d1717', .38);
        });
        strip(z - foot, .58, z + foot, .58, '#332b28', .53);
        strip(z + foot, .58, z + foot, .35, '#130f10', .55);
        strip(z + .08, 1.84, z + .08, .58, '#1f181a', .64);
        strip(z - .32, 1.98, z + .32, 1.98, '#544943', .84);
        strip(z - .24, 2, z + .01, 2, '#b3a99d', .86);
        strip(z + .32, 1.98, z + .32, 1.64, '#41302b', .77);
        row(z, 5.1, x => {
            for (const u of [x + .43, x + 1.36]) {
                board(u, .54, .63, 1.07, .47, '#120f11', .64);
                board(u, .44, .62, .76, .71, '#463731', .69);
                board(u, .44, .61, .18, .73, '#5a4940', .72);
            }
        });
    }

    // Only a very tall crop sees the tactile edge of the near platform.
    const top = 10.5;
    if (project(0, top, edge)[1] > end) return;
    strip(edge, top, edge + .39, top, '#d6a534', .67);
    const stop = distance * (1 - 1 / 128);
    row(edge, 5.5, x => {
        const at = (u: number, z: number) => project(x + u, top, z);
        tile([at(0, edge + .39), at(5.5, edge + .39), at(5.5, edge + 5.5), at(0, edge + 5.5)], '#b27727', .7, 'paving');
        for (let z = edge + .65; z < edge + 5.5 && at(0, z - .24)[1] < end; z += .55) {
            for (let i = 0; i < 10; i++) {
                const u = .275 + i * .55;
                const bump = (d: number, r: number) => Array.from({ length: 10 }, (_, n): Point => {
                    const angle = n * Math.PI / 5;
                    return at(u + r * Math.cos(angle), d + r * Math.sin(angle));
                });
                tile(bump(z, .168), '#6b461e', .73, 'plaster');
                tile(bump(z - .042, .14), '#c79643', .94, 'plaster');
            }
        }
        tile([at(0, edge + 5.5), at(5.5, edge + 5.5), at(5.5, stop), at(0, stop)], paving, .68, 'paving');
    });
}
