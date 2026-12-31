import { LatheGeometry, Vector2, type Group } from 'three';
import { block, oval, part, sample, sides, surface, trim, type XYZ } from '../car/parts.ts';
import { powell } from './dimensions.ts';
import type { Finishes } from './finish.ts';
import { rod, sideSign } from './joinery.ts';

const { height, eave } = powell;

// The raised centre of the Bombay roof sits on a glazed lantern. Each
// projecting hood has a rolled leading edge and an exposed wood soffit.
function canopy(g: Group, m: Finishes, soffit: Finishes['oak'], width: number, half: number, top: number, camber: number) {
    const arch = (z: number, offset: number) => sample(20, t => {
        const u = 2 * t - 1;
        return [width * u, top - camber * u * u + offset, z];
    });
    surface(g, m.canvas, [arch(-half, 0), arch(half, 0)]);
    surface(g, soffit, [arch(half, -0.052), arch(-half, -0.052)]);
    for (const s of sides) {
        surface(g, m.wine, [arch(s * half, 0), arch(s * half, -0.052)]);
        trim(g, m.rail, 0.014, arch(s * half, -0.012));
        trim(g, m.ivory, 0.01, arch(s * half, -0.049));
        block(g, m.wine, [s * width, top - camber - 0.025, 0], [0.035, 0.056, half * 2]);
        rod(g, m.ivory, 0.009, [s * (width + 0.018), top - camber - 0.036, -half],
            [s * (width + 0.018), top - camber - 0.036, half]);
    }
    return arch;
}

function lantern(g: Group, m: Finishes) {
    const half = 3.351, span = 0.644, pitch = 2 * half / 10;
    for (const s of sides) {
        for (let i = 0; i <= 10; i++) {
            const z = -half + i * pitch;
            block(g, m.rail, [s * span, 2.809, z], [0.072, 0.422, 0.059]);
            if (i < 10) block(g, m.iron, [s * span, 2.854, z + pitch / 2], [0.028, 0.26, pitch]);
        }
        for (const y of [2.708, 2.812, 2.985]) {
            block(g, m.oak, [s * span, y, 0], [0.085, 0.047, half * 2]);
        }
        const z = s * half;
        const arch = (height: number, rise: number) => sample(20, t =>
            [s * span * (2 * t - 1), height + 4 * rise * t * (1 - t), z]);
        surface(g, m.iron, [arch(2.997, 0.123), arch(2.682, 0.073)]);
        for (const y of [2.796, 2.846]) {
            block(g, m.rail, [0, y, z], [1.308, 0.042, 0.064]);
        }
        block(g, m.rail, [0, 2.982, z], [0.057, 0.285, 0.065]);
        trim(g, m.rail, 0.034, arch(2.97, 0.119));
        const flare = (d: number) => sample(20, t => {
            const x = (t - 0.5) * 1.28;
            return [x, 2.812 - x * x * 0.415 + d, z + s * (0.242 - x * x * 0.364)];
        });
        surface(g, m.oak, [arch(2.641, 0.171), flare(0)]);
        trim(g, m.rail, 0.014, flare(0));
    }
    canopy(g, m, m.oak, 0.797, 3.834, height, 0.146);
}

function routeBoards(g: Group, m: Finishes) {
    const middle = 0.209;
    for (const s of sides) {
        block(g, m.wine, [s * 1.011, 2.746, middle], [0.046, 0.3, 3.874]);
        sideSign(g, m.line, s * 1.04, 2.746, middle, 3.852, 0.281);
        for (const t of sides) {
            const z = middle + t * 1.951;
            block(g, m.rail, [s * 1.011, 2.746, z], [0.081, 0.32, 0.062]);
            rod(g, m.gold, 0.017, [s * 0.832, 2.61, z], [s * 1.006, 2.852, z]);
            oval(g, m.gold, [s * 1.011, 2.907, z], [0.034, 0.033, 0.034]);
        }
    }
}

function bell(g: Group, m: Finishes) {
    const profile = [[0.006, 0.071], [0.054, 0.066], [0.085, 0.048], [0.109, 0.018],
        [0.125, 0], [0.123, -0.011], [0.103, -0.01], [0.069, 0.032], [0, 0.049]];
    const p: XYZ = [0, 2.863, -3.695];
    part(g, m.gold, new LatheGeometry(profile.map(([r, y]) => new Vector2(r, y)), 28), p);
    rod(g, m.iron, 0.014, [0, 2.695, p[2]], [0, 2.952, p[2]]);
    rod(g, m.iron, 0.009, [0, 2.715, p[2]], [0.15, 2.843, p[2]]);
    oval(g, m.iron, [0.146, 2.847, p[2]], [0.026, 0.025, 0.025]);
}

export function roof(g: Group, m: Finishes) {
    const arch = canopy(g, m, m.lamplit, 1.116, 4.187, eave + 0.18, 0.132);
    for (const z of [powell.front, powell.partition, powell.cabinEnd]) {
        const top = arch(z - 0.017, -0.044).slice(1, -1);
        surface(g, m.wine, [top, top.map(([x, , v]) => [x, eave - 0.024, v])]);
        trim(g, m.rail, 0.011, top);
    }
    for (let i = -5; i <= 5; i++) {
        trim(g, m.mahogany, 0.022, arch(i * 0.805, -0.058));
        if (i % 2 === 0) {
            rod(g, m.gold, 0.043, [0, 2.57, i * 0.805], [0, 2.644, i * 0.805]);
            oval(g, m.bulb, [0, 2.544, i * 0.805], [0.059, 0.057, 0.059]);
        }
    }
    lantern(g, m);
    routeBoards(g, m);
    bell(g, m);
}
