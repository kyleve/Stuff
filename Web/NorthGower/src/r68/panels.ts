import { Group, PlaneGeometry, type Material } from 'three';
import { block, part, surface, type XYZ } from '../car/parts.ts';
import type { Finishes } from './finish.ts';

export function decal(g: Group, m: Material, p: XYZ, width: number, height: number) {
    return part(g, m, new PlaneGeometry(width, height), p);
}

// Build a continuous surround between corresponding points on rounded
// rectangles. The opening is real so the seats show through both walls.
function outline(width: number, height: number, radius: number, z: number): XYZ[] {
    const points: XYZ[] = [];
    for (let i = 0; i < 4; i++) {
        const x = (i === 0 || i === 3 ? 1 : -1) * (width / 2 - radius);
        const y = (i < 2 ? 1 : -1) * (height / 2 - radius);
        for (let j = 0; j <= 5; j++) {
            const a = (i + j / 5) * Math.PI / 2;
            points.push([x + Math.cos(a) * radius, y + Math.sin(a) * radius, z]);
        }
    }
    points.push(points[0]);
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
