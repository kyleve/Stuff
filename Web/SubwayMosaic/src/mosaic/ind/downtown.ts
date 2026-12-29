import type { PlaceTile } from '../../rendering/geometry.ts';
import { ordinalKeys, type Design } from '../design.ts';
import { glassGrid, inlay } from '../ind-cuts.ts';
import { surround } from '../surround.ts';
import { canalCapital } from './canal-letters.ts';
import { springOriginal, springReplacement } from './spring-letters.ts';

type Copy = Pick<Design, 'text' | 'line2' | 'layout'>;

// Spacing belongs to the photographed alphabet. The same outline
// on a different rim keeps its bearings and exceptional pairs.
function spacing(normal: number, pairs: Readonly<Record<string, number>>) {
    return (left: string | undefined, right: string) =>
        !left || left === ' ' || right === ' ' ? 0 : pairs[left + right] ?? normal;
}

// Measure the opening in wall tiles and the field inside it in glass
// pieces. The two Spring Street replacements fill the same opening
// with different rim counts.
const spring = { across: 22, courses: 5, top: 2, bottom: 2, rim: 'square' } as const;
const replacement = {
    ...spring, height: 11, columns: 88, padding: 10, gap: spacing(2, { 'T.': -1 }), shift: 0, joints: { field: .073, letter: .059 },
};
const canal = {
    across: 26, courses: 6, height: 14, columns: 108, top: 3, bottom: 4, shift: .5,
    gap: spacing(1, { UP: 2, WN: 2, ST: 0, PT: 0, TO: 0, OW: 0, 'T.': -1 }),
    // The blue rim leaves 18 columns around CANAL ST. and 15 around
    // UPTOWN. Preserve a margin even on very short custom names.
    padding: (length: number) => Math.max(12, Math.min(18, Math.round(length / 5))),
    joints: { field: .14, letter: .099 },
};
const tablets = {
    spring: {
        ...spring, capital: springOriginal, height: 14, columns: 111, padding: 15,
        gap: spacing(2, { RI: 3, ST: 1, 'T.': -2 }),
        // Six clear columns on the left and nine after the period.
        shift: 1.5, border: 30, joints: { field: .075, letter: .061 },
    },
    prince: { ...replacement, capital: springReplacement('grid'), border: 29 },
    charlton: { ...replacement, capital: springReplacement('angled'), border: 30 },
    canal: { ...canal, capital: canalCapital(false), border: 38, rim: 'square' },
    express: { ...canal, padding: 18, capital: canalCapital(true), border: 26, rim: 'half' },
} as const;

export type DowntownSetting = keyof typeof tablets;
type Tablet = { setting: DowntownSetting };

function line(text: string, setting: DowntownSetting, height: number) {
    const { capital, gap } = tablets[setting];
    let width = 0;
    const letters = ordinalKeys(text).map((key, i, keys) => {
        const glyph = capital(key, 7319 + 1337 * i + key.charCodeAt(0), height);
        const x = width + gap(keys[i - 1], key);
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
    const { padding, across, columns, border, courses, top, bottom, shift, rim, joints } = tablets[frame.setting];
    const { upper, lower } = downtownRows(design, frame);
    const rows = upper.height + top + bottom + (lower ? lower.height + 3 : 0);
    const length = Math.max(upper.width, lower?.width ?? 0);
    const cols = length + (typeof padding === 'number' ? padding : padding(length));
    // Between the express tracks each black rim piece spans a full
    // wall square but covers only half its height.
    const piece = across / border;
    const edge = rim === 'half' ? piece / 2 : piece;
    const span = Math.round((across - 2 * edge) * cols / columns + 2 * edge);
    const inset = pitch * edge;
    const width = span * pitch - 2 * inset;
    const tall = courses + (lower ? lower.height < upper.height ? 2 : 3 : 0);
    const height = tall * pitch - 2 * inset;
    const unit = height / rows;
    function draw(tile: PlaceTile) {
        const rimJoint = { ceramicJoint: inset * .068 };
        surround(width, height, 0, inset, pitch * piece, 'outer', (shape, material) => tile(shape, material, 0, rimJoint));
        const cut = glassGrid(cols, rows, width / cols, unit, tile);
        const write = inlay(cols, 1, cut, x => Math.round(x - shift));
        write(upper, top);
        if (lower) write(lower, upper.height + top + 3);
    }
    return { width, height, inset, glass: { pitch: unit, joints }, draw };
}
