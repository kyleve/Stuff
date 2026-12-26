import { Group } from 'three';
import { rail } from '../car/vehicles.ts';
import { block, disc, ring, sample, sides, surface, type XYZ } from '../car/parts.ts';
import type { Finishes } from './finish.ts';
import { aperture, attach, decal, vent } from './panels.ts';

export const endWall = 11.02;
const halfWidth = 1.486;
const corner = 0.214;
const endSide = endWall - corner;
const eave = 3.328;
const skirt = 0.947;
const waist = 2.045;
const top = 3.128;
const pitch = rail.doorPitch;

function doorway(g: Group, m: Finishes, x: number) {
    const d = rail.doorWidth;
    const topDoor = rail.floor + rail.doorHeight;
    const surround = (top - topDoor) / 2;
    block(g, m.sill, [x, rail.floor - 0.036, 0.001], [d + 0.13, 0.084, 0.085]);
    block(g, m.black, [x, rail.floor - 0.097, -0.036], [d + 0.084, 0.058, 0.108]);
    block(g, m.marker, [x, rail.floor - 0.014, 0.044], [d, 0.016, 0.009]);
    block(g, m.alloy, [x, topDoor + surround, -0.028], [d + 0.082, 2 * surround, 0.088]);
    const paneBottom = 2.055, paneTop = topDoor - 0.023;
    const half = d / 2;
    for (const s of sides) {
        const cx = x + s * (half / 2 + 0.007);
        const edge = x + s * (half + 0.022);
        const height = topDoor - rail.floor;
        block(g, m.black, [edge, rail.floor + height / 2, -0.03], [0.043, height, 0.075]);
        block(g, m.steel, [edge + s * 0.01, rail.floor + height / 2, 0.016], [0.023, height, 0.018]);
        block(g, m.alloy, [cx, (rail.floor + paneBottom) / 2, -0.026], [half - 0.012, paneBottom - rail.floor, 0.03]);
        aperture(g, m, [cx, (paneTop + paneBottom) / 2, -0.011], [half - 0.012, paneTop - paneBottom],
            [0.438, 0.826], 0.082, m.alloy);
        block(g, m.sill, [cx, topDoor - 0.011, -0.028], [half, 0.023, 0.038]);
    }
    block(g, m.black, [x, (topDoor + rail.floor) / 2, -0.009], [0.031, rail.doorHeight, 0.04]);
}

// The long stainless panels are pressed, with two sets of flutes and a
// broad flat section between. Leave the courses uninterrupted at the cab.
function ribbing(g: Group, m: Finishes, x: number, width: number) {
    const profile: [number, number][] = [[skirt, -0.026], [skirt + 0.035, 0]];
    for (const y of [1.202, 1.293, 1.384, 1.864, 1.952, 2.024]) {
        profile.push([y - 0.026, 0], [y - 0.01, 0.018], [y + 0.006, 0.018], [y + 0.018, 0]);
    }
    profile.push([waist, 0]);
    surface(g, m.alloy, profile.map(([y,z]) => [[x - width / 2, y, z], [x + width / 2, y, z]]));
    block(g, m.sill, [x, skirt + 0.035, -0.029], [width, 0.07, 0.035]);
}

function sideWall(body: Group, m: Finishes, sign: number) {
    const wall = new Group();
    const opening = rail.doorWidth / 2 + 0.042;
    const span = pitch - 2 * opening;
    const mid = (waist + top) / 2;
    block(wall, m.steel, [0, (top + eave) / 2, -0.026], [2 * endSide, eave - top, 0.052]);
    block(wall, m.chrome, [0, eave - 0.024, 0.004], [2 * endSide, 0.021, 0.015]);
    for (let i = 0; i < 4; i++) {
        const x = (i - 1.5) * pitch;
        doorway(wall, m, x);
        for (const side of sides) {
            const xx = x + (opening + 0.185) * side;
            block(wall, m.iron, [xx, 2.977, 0.019], [0.082, 0.102, 0.052]);
            block(wall, m.liner, [xx, 2.991, 0.051], [0.06, 0.027, 0.015]);
            block(wall, m.rubber, [xx, 2.95, 0.05], [0.059, 0.022, 0.012]);
        }
    }
    for (const i of [-1, 0, 1]) {
        const x = pitch * i;
        ribbing(wall, m, x, span);
        block(wall, m.liner, [x, 1.592, -0.052], [span, 0.905, 0.024]);
        aperture(wall, m, [x, mid, 0], [span, top - waist], [1.55, 0.889], 0.068);
        block(wall, m.chrome, [x, 2.774, 0.002], [1.55, 0.044, 0.031]);
        if (i !== 0) {
            const plaque = x + i * 1.248;
            block(wall, m.iron, [plaque, 2.948, 0.012], [0.667, 0.292, 0.022]);
            decal(wall, m.number, [plaque, 2.948, 0.028], 0.648, 0.27);
            if (i * sign > 0) decal(wall, m.flag, [x - i * 1.218, 2.75, 0.014], 0.457, 0.239);
            else {
                block(wall, m.black, [x, 2.891, -0.084], [1.56, 0.329, 0.088]);
                decal(wall, m.destination, [x, 2.892, -0.035], 1.51, 0.304);
            }
        }
    }
    const length = endSide - (pitch * 1.5 + opening);
    for (const side of sides) {
        const cx = side * (endSide - length / 2);
        ribbing(wall, m, cx, length);
        const pane = 0.806;
        aperture(wall, m, [side * (endSide - pane / 2), mid, 0], [pane, top - waist], [0.468, 0.858], 0.062);
        block(wall, m.steel, [cx - side * pane / 2, mid, -0.017], [length - pane, top - waist, 0.034]);
        if (side === sign) {
            const x = cx - side * 0.313;
            disc(wall, m.alloy, [x, 2.562, 0.017], 0.336, 0.028);
            ring(wall, m.chrome, [x, 2.562, 0.033], 0.322, 0.007);
            decal(wall, m.roundel, [x, 2.562, 0.036], 0.649, 0.649);
        }
        for (let i = 0; i < 38; i++) {
            const x = (i + 0.5) * endSide / 38;
            disc(wall, m.sill, [side * x, 3.233, 0.001], 0.01, 0.006);
        }
    }
    wall.position.x = sign * halfWidth;
    wall.rotation.y = sign * Math.PI / 2;
    attach(body, wall);
}

function roof(g: Group, m: Finishes) {
    const cap = (angle: number): XYZ[] => {
        const inset = corner * (1 - Math.cos(angle));
        const width = halfWidth - Math.abs(inset);
        const rise = rail.height - eave - 0.158 * (1 - Math.cos(angle));
        return sample(48, t => {
            const a = Math.PI * t;
            return [-Math.cos(a) * width, eave + rise * Math.sin(a), Math.sign(angle) *
                (endSide + corner * Math.abs(Math.sin(angle)))];
        });
    };
    const layers = Array.from({ length: 11 }, (_, i) => cap((i - 5) * Math.PI / 10));
    surface(g, m.alloy, layers);
    for (const s of sides) {
        const contour = cap(s * Math.PI / 2);
        surface(g, m.steel, [contour, contour.map(([x, , z]) => [x, eave, z])]);
        for (const t of sides) {
            const bend = (y: number) => sample(10, f => {
                const a = f * Math.PI / 2;
                return [t * (halfWidth - corner + corner * Math.cos(a)), y, s * (endSide + corner * Math.sin(a))];
            });
            surface(g, m.steel, [bend(skirt), bend(eave)]);
        }
        // Raised roof seams follow the arched section, with a pair of louvres at each end.
        for (let n = 0; n < 12; n++) {
            const a = 0.144 + n * 0.113;
            const x = halfWidth * Math.cos(a), y = eave + (rail.height - eave) * Math.sin(a);
            block(g, m.steel, [s * x, y, 0], [0.019, 0.019, 2 * endSide])
                .rotation.z = -s * Math.atan(0.248 / Math.tan(a));
        }
        for (const z of [-9.24, 9.24]) {
            const grille = new Group();
            vent(grille, m, [0, 0, 0], 0.914, 0.327, 8);
            grille.rotation.set(-1.135, s * Math.PI / 2, 0, 'YXZ');
            grille.position.set(s * 1.29, 3.537, z);
            attach(g, grille);
        }
    }
}

export function shell(g: Group, m: Finishes) {
    for (const sign of sides) sideWall(g, m, sign);
    roof(g, m);
    block(g, m.iron, [0, 1.015, 0], [2.917, 0.141, 21.94]);
    block(g, m.rubber, [0, 1.12, 0], [2.911, 0.07, 21.32]);
}
