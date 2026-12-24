import { Color } from 'three';
import { trim, type Exterior } from './exterior.ts';

const shade = new Color(0xb6b6af), stained = new Color(0x263544);

export function lancets({ frame, solid }: Exterior, surround = trim) {
    // A pair of curved arch mouldings, with dark glazing between them.
    return function lancet(x: number, y: number, z: number, turn: number, width: number, height: number) {
        const { v, box } = frame(x, z, turn);
        const w = width / 2, spring = y + height - width * 0.73;
        box(0, y - 0.1, 0.05, width + 0.18, spring - y + 0.13, 0.16, surround);
        box(0, y, 0.14, width, spring - y, 0.05, stained);
        if (height > 3) {
            const mid = (spring + y) / 2;
            const reflection = new Color(0x4c606e);
            solid.quad(v(-w, mid, 0.17), v(w, mid, 0.17), v(w, spring, 0.17), v(-w, spring, 0.17),
                reflection, 1, 1, 0.53);
        }
        box(0, y - 0.14, 0.12, width + 0.35, 0.1, 0.29, shade);
        for (const side of [-1, 1]) {
            const arch = (t: number) => v(side * w * (1 - t * t), spring + t * (height + y - spring), 0.164);
            for (let i = 0; i < 6; i++) {
                const a = arch(i / 6), b = arch((i + 1) / 6);
                const centre = v(0, spring, 0.164);
                solid.quad(a, b, centre, centre, stained);
                solid.beam(a, b, 0.073, 0.073, surround, 5);
            }
            box(w * side, y, 0.18, 0.085, spring - y, 0.08, surround);
        }
        box(0, y, 0.18, 0.055, height, 0.06, surround);
        for (const level of [spring, (y + spring) / 2]) box(0, level, 0.18, width, 0.061, 0.08, shade);
    };
}
