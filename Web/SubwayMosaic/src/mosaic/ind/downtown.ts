import type { PlaceTile } from '../../rendering/geometry.ts';
import { ordinalKeys, type Design } from '../design.ts';
import { glassGrid, inlay } from '../ind-cuts.ts';
import { surround } from '../surround.ts';
import { springOriginal, springReplacement } from './spring-letters.ts';
import type { Frame } from './frames.ts';

type Tablet = Pick<Extract<Frame, { form: 'downtown' }>, 'setting'>;
type Copy = Pick<Design, 'text' | 'line2' | 'layout'>;

// Measure the opening in wall tiles and the field inside it in glass
// pieces. The replacement has fewer, larger pieces on the same wall.
const replacement = { height: 11, across: 22, columns: 88, padding: 10 };
const tablets = {
    spring: { capital: springOriginal, height: 14, across: 22, columns: 111, padding: 15, border: 30 },
    prince: { ...replacement, capital: springReplacement('grid'), border: 29 },
    charlton: { ...replacement, capital: springReplacement('angled'), border: 30 },
};

function gap(left: string, right: string, setting: Tablet['setting']) {
    if (!left || left === ' ' || right === ' ') return 0;
    const pair = left + right;
    if (setting === 'spring') {
        if (pair === 'RI') return 3;
        if (pair === 'ST') return 1;
        if (pair === 'T.') return -2;
    }
    return pair === 'T.' ? -1 : 2;
}

function line(text: string, setting: Tablet['setting'], height: number) {
    const { capital } = tablets[setting];
    let width = 0;
    const letters = ordinalKeys(text).map((key, i, keys) => {
        const glyph = capital(key, 7319 + 1337 * i + key.charCodeAt(0), height);
        const x = width + gap(keys[i - 1], key, setting);
        width = x + glyph.width;
        return { x, key, glyph };
    });
    return { letters, width, height };
}

export function downtownRows({ text, line2, layout }: Copy, { setting }: Tablet) {
    const { height } = tablets[setting];
    const upper = line(text, setting, height);
    const lower = line2 ? line(line2, setting, layout === 'subtitle' ? height - 3 : height) : undefined;
    return { upper, lower };
}

export function downtownTablet(design: Copy, frame: Tablet, pitch: number) {
    const { padding, across, columns, border } = tablets[frame.setting];
    const { upper, lower } = downtownRows(design, frame);
    const rows = upper.height + 4 + (lower ? lower.height + 3 : 0);
    const cols = Math.max(upper.width, lower?.width ?? 0) + padding;
    // The two replacements fill the same opening with different rim counts.
    // Keep the outside edges on wall joints as the inscription grows.
    const rim = across / border;
    const span = Math.round((across - 2 * rim) * cols / columns + 2 * rim);
    const inset = pitch * rim;
    const width = span * pitch - 2 * inset;
    const height = (lower ? lower.height < upper.height ? 7 : 8 : 5) * pitch - 2 * inset;
    const unit = height / rows;
    const joints = frame.setting === 'spring' ? { field: .075, letter: .061 } : { field: .073, letter: .059 };
    function draw(tile: PlaceTile) {
        const rimJoint = { ceramicJoint: inset * .068 };
        surround(width, height, 0, inset, inset, 'outer', (shape, material) => tile(shape, material, 0, rimJoint));
        const cut = glassGrid(cols, rows, width / cols, unit, tile);
        // The original SPRING ST. leaves six clear columns on the
        // left and nine after the period. The replacement is centered.
        const offset = frame.setting === 'spring' ? 1.5 : 0;
        const write = inlay(cols, 1, cut, x => Math.round(x - offset));
        write(upper, 2);
        if (lower) write(lower, upper.height + 5);
    }
    return { width, height, inset, glass: { pitch: unit, joints }, draw };
}
