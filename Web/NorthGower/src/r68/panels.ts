import { Group, PlaneGeometry, type Material } from 'three';
import { block, part, surface, type XYZ } from '../car/parts.ts';
import { rail } from './dimensions.ts';
import type { Finishes } from './finish.ts';

export function decal(g: Group, m: Material, p: XYZ, width: number, height: number) {
    return part(g, m, new PlaneGeometry(width, height), p);
}

// Build a continuous surround between corresponding points on rounded
// rectangles. The opening is real so the seats show through both walls.
function outline(width: number, height: number, radius: number, z: number, sections = 1): XYZ[] {
    const points: XYZ[] = [];
    for (let i = 0; i < 4; i++) {
        const x = (i === 0 || i === 3 ? 1 : -1) * (width / 2 - radius);
        const y = (i < 2 ? 1 : -1) * (height / 2 - radius);
        for (let j = 0; j <= 5; j++) {
            const a = (i + j / 5) * Math.PI / 2;
            points.push([x + Math.cos(a) * radius, y + Math.sin(a) * radius, z]);
        }
        // A single straight edge would cut across the bowed cab, leaving
        // the glazing proud of the seal or gaps along the roof seam.
        for (let j = 1; j < sections; j++) {
            const t = 1 - 2 * j / sections;
            if (i % 2 === 0) points.push([x * t, Math.sign(y) * height / 2, z]);
            else points.push([Math.sign(x) * width / 2, y * t, z]);
        }
    }
    points.push([...points[0]]);
    return points;
}

export function aperture(g: Group, m: Finishes, at: XYZ, panel: [number, number], opening: [number, number],
    radius: number, skin = m.steel) {
    const contour = (extra: number, depth: number) =>
        outline(opening[0] + 2 * extra, opening[1] + 2 * extra, radius + extra, depth);
    function band(mat: Material, ...rows: XYZ[][]) {
        surface(g, mat, rows).position.set(...at);
    }
    band(skin, outline(...panel, 0, 0), contour(0.036, 0));
    if (skin === m.steel && panel[0] > 2) band(m.liner, outline(...panel, 0, -0.042), contour(-0.002, -0.042));
    band(m.chrome, contour(0.036, 0), contour(0.026, 0.015), contour(0.013, 0.015), contour(0.011, 0.004));
    band(m.black, contour(0.011, 0.004), contour(0, 0.006), contour(-0.006, -0.032));
    band(m.glass, contour(0, -0.016), contour(-radius, -0.016), outline(0, 0, 0, -0.016));
}

// A wide gasket surrounds the polished channel on the cab panes.
// Offset the opening towards the outside to leave room for the handles.
export function windscreen(g: Group, m: Finishes, side: number, base: number) {
    const { pane, brow, jamb, eave } = rail;
    const y = (base + eave) / 2;
    const contour = (extra: number, depth: number) =>
        outline(0.692 + 2 * extra, 1.006 + 2 * extra, 0.071 + extra, depth, 16);
    const edge = outline(brow - jamb, eave - base, 0, 0, 16);
    for (const p of edge) p[0] += side * ((brow + jamb) / 2 - pane);
    function band(mat: Material, ...rows: XYZ[][]) {
        surface(g, mat, rows).position.set(side * pane, y, 0);
    }
    band(m.steel, edge, contour(0.061, 0), contour(0.047, -0.018));
    band(m.rubber, contour(0.047, -0.018), contour(0.038, -0.034), contour(0.024, -0.036));
    band(m.chrome, contour(0.024, -0.036), contour(0.023, -0.014), contour(0.009, -0.012));
    band(m.black, contour(0.009, -0.012), contour(0, -0.024), contour(-0.003, -0.051));
    band(m.glass, contour(0, -0.037), contour(-0.071, -0.037), outline(0, 0, 0, -0.037, 16));
}

// Flatten only fixed sections. Axles, both trucks and the suspension
// remain separate pivots in the browser and the baked Metal mesh.
export function attach(body: Group, group: Group) {
    group.updateMatrixWorld();
    for (const child of [...group.children]) body.attach(child);
}

export function vent(g: Group, m: Finishes, [x, y, z]: XYZ, width: number, height: number, slots: number) {
    block(g, m.sill, [x, y, z], [width + 0.045, height + 0.035, 0.017]);
    block(g, m.black, [x, y, z + 0.011], [width, height, 0.009]);
    for (let i = 0; i < slots; i++) {
        block(g, m.alloy, [x, y + ((i + 0.5) / slots - 0.5) * height, z + 0.021],
            [width, 0.46 * height / slots, 0.016]).rotation.x = 0.29;
    }
    for (let i = -1; i < 2; i++) block(g, m.steel, [x + i * width * 0.25, y, z + 0.03], [0.014, height, 0.012]);
}
