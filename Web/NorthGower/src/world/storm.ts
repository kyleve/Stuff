import { Color, Vector3 } from 'three';
import survey from './data/storm.json' with { type: 'json' };
import type { Elevation } from './elevation.ts';
import type { Faces } from './geometry.ts';
import { margins } from './margins.ts';
import { bearing, clamp, distance, offset, type Point } from './roads.ts';

const iron = new Color(0x544e48), rim = new Color(0x736e65), rust = new Color(0x47382f), dark = new Color(0x191818);

// A catch basin can be listed just inside the walk. Slide the grate to
// the gutter and away from either expansion joint on that section.
function inGutter(p: Point) {
    let closest = Infinity;
    let pose;
    for (const strip of margins) {
        if (distance(p, strip) > strip.radius + 2) continue;
        const [a, b] = strip.edge;
        const length = distance(a, b);
        const along = ((p.x - a.x) * (b.x - a.x) + (p.z - a.z) * (b.z - a.z)) / length;
        const angle = bearing(a, b);
        const gap = distance(offset(a, angle, 0, clamp(along, 0, length)), p);
        if (gap < closest) {
            closest = gap;
            const centre = offset(a, angle, -0.392, clamp(along, 0.36, length - 0.36));
            pose = { ...centre, heading: angle, grate: true };
        }
    }
    if (!pose || closest > 1.7) throw new Error('A surveyed catch basin has lost its curb.');
    return pose;
}

export const stormDrains = [
    ...survey.grates.map(([x, z]) => inGutter({ x, z })),
    ...survey.covers.map(([x, z]) => ({ x, z, heading: 0, grate: false })),
];

// The road has a crown. Sample it at the individual corners rather than
// letting the downhill edge float or the slots sink under the asphalt.
export function drain(site: typeof stormDrains[number], ground: Elevation, metal: Faces, concrete: Faces) {
    const v = (x: number, z: number, rise: number) => {
        const p = offset(site, site.heading, x, z);
        return new Vector3(p.x, ground(p) + rise, p.z);
    };
    const plate = (x: number, z: number, width: number, depth: number, y: number, tint: Color) => {
        const a = x - width / 2, b = x + width / 2, c = z - depth / 2, d = z + depth / 2;
        metal.quad(v(a, c, y), v(b, c, y), v(b, d, y), v(a, d, y), tint);
    };
    if (site.grate) {
        // A cast surround beds the iron frame into the asphalt. Keep a
        // narrow dark seam between metal and concrete.
        concrete.quad(v(-0.44, -0.51, 0.004), v(0.345, -0.51, 0.019),
            v(0.345, 0.51, 0.019), v(-0.44, 0.51, 0.004), new Color(0.46, 0.48, 0.49), 0.34, 0.41);
        plate(0, 0, 0.658, 0.732, 0.020, dark);
        plate(0, 0, 0.63, 0.697, 0.022, rust);
        plate(0, 0, 0.592, 0.665, 0.024, dark);
        for (const side of [-1, 1]) {
            plate(side * 0.27, 0, 0.036, 0.65, 0.031, rim);
            plate(0, side * 0.297, 0.52, 0.047, 0.031, iron);
        }
        for (let i = -4; i <= 4; i++) {
            plate(0, i * 0.061, 0.517, 0.027, 0.029, iron);
            plate(0, i * 0.061 - 0.009, 0.517, 0.006, 0.031, rim);
        }
        for (const x of [-0.1, 0.1]) plate(x, 0, 0.021, 0.56, 0.028, iron);
    } else {
        const disc = (radius: number, y: number, tint: Color) => {
            const point = (i: number) => v(Math.cos(i * Math.PI / 16) * radius, Math.sin(i * Math.PI / 16) * radius, y);
            const centre = v(0, 0, y);
            for (let i = 0; i < 32; i++) metal.quad(point(i), point(i + 1), centre, centre, tint);
        };
        disc(0.372, 0.012, rim);
        disc(0.336, 0.017, dark);
        disc(0.313, 0.023, iron);
        for (let i = -4; i <= 4; i++) {
            const size = 2 * Math.sqrt(0.28 ** 2 - (i * 0.062) ** 2);
            plate(0, i * 0.062, size, 0.012, 0.027, rim);
            plate(i * 0.062, 0, 0.012, size, 0.027, rim);
        }
        for (const x of [-0.3, 0.3]) plate(x, 0, 0.024, 0.083, 0.028, dark);
    }
}
