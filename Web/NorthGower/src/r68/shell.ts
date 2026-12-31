import { Group } from 'three';
import { doorLeaf } from '../car/doors.ts';
import { cabDepth, rail } from './dimensions.ts';
import { block, disc, ring, sample, sides, surface, type XYZ } from '../car/parts.ts';
import type { Finishes } from './finish.ts';
import { aperture, attach, decal, vent } from './panels.ts';

const { halfBody: halfWidth, eave, skirt } = rail;
const corner = halfWidth - rail.brow;
// The crown rolls farther along the car than the corner turns
// across it. Give the longitudinal arc its own radius so changing
// the window width doesn't flatten the transition into the roof.
const endSide = cabDepth(rail.brow) - 0.224;
const waist = rail.waist;
const top = 3.128;
const pitch = rail.doorPitch;

function doorway(g: Group, m: Finishes, x: number, leafFor: (sign: number) => Group) {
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
        const leaf = leafFor(s);
        block(leaf, m.alloy, [cx, (rail.floor + paneBottom) / 2, -0.026], [half - 0.012, paneBottom - rail.floor, 0.03]);
        aperture(leaf, m, [cx, (paneTop + paneBottom) / 2, -0.011], [half - 0.012, paneTop - paneBottom],
            [0.438, 0.826], 0.082, m.alloy);
        block(leaf, m.sill, [cx, topDoor - 0.011, -0.028], [half, 0.023, 0.038]);
        block(leaf, m.black, [x + s * 0.008, (topDoor + rail.floor) / 2, -0.009], [0.016, rail.doorHeight, 0.04]);
    }
}

// The long stainless panels are pressed, with two sets of flutes and a
// broad flat section between. Leave the courses uninterrupted at the cab.
function ribbing(g: Group, m: Finishes, x: number, width: number) {
    const profile: [number, number][] = [[skirt, -0.026], [skirt + 0.035, 0]];
    for (const y of [1.202, 1.293, ...rail.belt, 1.952, 2.024]) {
        profile.push([y - 0.026, 0], [y - 0.01, 0.018], [y + 0.006, 0.018], [y + 0.018, 0]);
    }
    profile.push([waist, 0]);
    surface(g, m.alloy, profile.map(([y,z]) => [[x - width / 2, y, z], [x + width / 2, y, z]]));
    block(g, m.sill, [x, skirt + 0.035, -0.029], [width, 0.07, 0.035]);
}

function sideWall(body: Group, m: Finishes, sign: number) {
    const wall = new Group();
    const forward = sign > 0 ? new Group() : wall;
    const back = sign > 0 ? new Group() : wall;
    const opening = rail.doorWidth / 2 + 0.042;
    const span = pitch - 2 * opening;
    const mid = (waist + top) / 2;
    block(wall, m.steel, [0, (top + eave) / 2, -0.026], [2 * endSide, eave - top, 0.052]);
    block(wall, m.chrome, [0, eave - 0.017, 0.004], [2 * endSide, 0.021, 0.015]);
    for (let i = 0; i < 4; i++) {
        const x = (i - 1.5) * pitch;
        doorway(wall, m, x, s => s > 0 ? forward : back);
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
        const signWindow = i * sign < 0;
        block(wall, m.alloy, [x, signWindow ? 2.634 : 2.774, 0.002], [1.55, 0.051, 0.031]);
        if (i !== 0) {
            const plaque = x + i * 1.248;
            block(wall, m.iron, [plaque, 2.948, 0.012], [0.667, 0.292, 0.022]);
            decal(wall, m.number, [plaque, 2.948, 0.028], 0.648, 0.27);
            if (i < 0) decal(wall, m.flag, [plaque, 2.571, 0.014], 0.663, 0.346);
            if (signWindow) {
                block(wall, m.black, [x, 2.849, -0.084], [1.56, 0.416, 0.088]);
                decal(wall, m.destination, [x, 2.844, -0.035], 1.51, 0.371);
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
            disc(wall, m.sill, [side * x, 3.192, 0.001], 0.01, 0.006);
        }
    }
    wall.position.x = sign * halfWidth;
    wall.rotation.y = sign * Math.PI / 2;
    attach(body, wall);
    if (sign > 0) {
        // The subway panels slide into pockets behind the fluted shell.
        // Bake the wall rotation before tapering the windows and doors.
        for (const leaf of [forward, back]) {
            leaf.position.copy(wall.position);
            leaf.rotation.copy(wall.rotation);
            const travel = (rail.doorWidth / 2 + 0.014) * (leaf === forward ? -1 : 1);
            attach(doorLeaf(body, -0.098, travel), leaf);
        }
    }
}

// Sweep the same cross-section up from the sides and forward over each
// cab. The rise falls to zero as the roof turns down to meet the windscreen.
// At the eaves the end of each section traces the rounded vertical corner.
const arc = Math.PI / 2;
function shoulder(angle: number, x: number) {
    return endSide + (cabDepth(x) - endSide) * Math.sin(angle);
}

// A broad crown and tighter shoulders than a half ellipse. The seams
// and vents sit on this same profile so they follow changes to the roof.
function crown(angle: number) {
    return (rail.height - eave) * Math.sin(angle) * (1 + 0.29 * Math.cos(angle) ** 2);
}

function roofSlope(angle: number) {
    const dx = halfWidth * Math.sin(angle);
    const dy = (rail.height - eave) * Math.cos(angle) * (1.29 - 0.87 * Math.sin(angle) ** 2);
    return Math.atan2(dy, dx);
}

function roof(g: Group, m: Finishes) {
    const layers: XYZ[][] = [];
    for (const s of sides) {
        const cap = (angle: number) => {
            const width = rail.brow + corner * Math.cos(angle);
            return sample(48, t => {
                const x = -Math.cos(Math.PI * t) * width;
                return [x, eave + Math.cos(angle) * crown(Math.PI * t), s * shoulder(angle, x)];
            });
        };
        const sections = Array.from({ length: 13 }, (_, i) => cap(arc * i / 12));
        layers.push(...(s < 0 ? sections.reverse() : sections));
        for (const t of sides) {
            const bend = (y: number, rib = 0) => sample(12, f => {
                const x = t * (rail.brow + corner * Math.cos(f * arc));
                return [x + t * rib * Math.cos(f * arc), y, s * (shoulder(f * arc, x) + rib * Math.sin(f * arc))];
            });
            surface(g, m.steel, [bend(skirt), bend(waist), bend(eave)]);
            for (const y of rail.belt) {
                surface(g, m.steel, [bend(y - 0.017), bend(y - 0.006, 0.012), bend(y + 0.008, 0.011), bend(y + 0.016)]);
            }
        }
        // Raised roof seams follow the arched section, with a pair of louvres at each end.
        for (let n = 0; n < 10; n++) {
            const a = 0.248 + n * 0.128;
            const x = halfWidth * Math.cos(a), y = eave + crown(a);
            block(g, m.steel, [s * x, y, 0], [0.016, 0.014, 2 * (endSide - 0.37)])
                .rotation.z = -s * roofSlope(a);
        }
        for (const z of [-9.24, 9.24]) {
            const grille = new Group();
            vent(grille, m, [0, 0, 0], 0.914, 0.327, 8);
            const a = 0.556;
            grille.rotation.set(roofSlope(a) - arc, s * arc, 0, 'YXZ');
            grille.position.set(s * halfWidth * Math.cos(a), eave + crown(a), z);
            attach(g, grille);
        }
    }
    surface(g, m.roof, layers);
}

export function shell(g: Group, m: Finishes) {
    for (const sign of sides) sideWall(g, m, sign);
    roof(g, m);
    block(g, m.iron, [0, 1.015, 0], [2.917, 0.141, 2 * endSide]);
    block(g, m.rubber, [0, 1.12, 0], [2.911, 0.07, 2 * endSide]);
}
