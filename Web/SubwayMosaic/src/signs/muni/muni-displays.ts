import { rect, text, type BaySign, type Measure } from '../bay/bay-art.ts';

// Trans-Lite's drawing shows three by five modules, including diagonal
// segments and quarter circles at the corners. These are silhouettes of
// the lit segments. All cells share the same fine seams in the glass.
const segments: Record<string, string> = {
    A: 'M0 5V1Q0 0 1 0H2Q3 0 3 1V5H2V3H1V5ZM1 1V2H2V1Z',
    B: 'M0 0H2Q3 0 3 1V2L2.5 2.5 3 3V4Q3 5 2 5H0ZM1 1V2H2V1ZM1 3V4H2V3Z',
    C: 'M3 1H1V4H3Q3 5 2 5H1Q0 5 0 4V1Q0 0 1 0H2Q3 0 3 1Z',
    D: 'M0 0H2Q3 0 3 1V4Q3 5 2 5H0ZM1 1V4H2V1Z',
    E: 'M3 0V1H1V2H2V3H1V4H3V5H0V0Z',
    F: 'M3 0V1H1V2H2V3H1V5H0V0Z',
    G: 'M3 1H1V4H2V3H1.5V2H3V5H1Q0 5 0 4V1Q0 0 1 0H2Q3 0 3 1Z',
    H: 'M0 0H1V2H2V0H3V5H2V3H1V5H0Z',
    I: 'M1 0H2V5H1Z',
    J: 'M2 0H3V4Q3 5 2 5H1Q0 5 0 4V3H1V4H2Z',
    K: 'M0 0H1V2L2 1V0H3V2L2 3 3 4V5H2V4L1 3V5H0Z',
    L: 'M0 0H1V4H3V5H0Z',
    M: 'M0 5V0H1L1.5 1 2 0H3V5H2V2L1.5 3 1 2V5Z',
    N: 'M0 0H1V1L2 2V0H3V5H2V4L1 3V5H0Z',
    O: 'M0 1Q0 0 1 0H2Q3 0 3 1V4Q3 5 2 5H1Q0 5 0 4ZM1 1V4H2V1Z',
    P: 'M0 0H2Q3 0 3 1V2Q3 3 2 3H1V5H0ZM1 1V2H2V1Z',
    Q: 'M0 1Q0 0 1 0H2Q3 0 3 1V3L2.5 4 3 5H1Q0 5 0 4ZM1 1V4L2 3V1Z',
    R: 'M0 0H2Q3 0 3 1V2L2 3 3 4V5H2V4L1 3V5H0ZM1 1V2H2V1Z',
    S: 'M3 1H1V2H2L3 3V4Q3 5 2 5H1Q0 5 0 4H2V3H1L0 2V1Q0 0 1 0H2Q3 0 3 1Z',
    T: 'M0 0H3V1H2V5H1V1H0Z',
    U: 'M0 0H1V4H2V0H3V4Q3 5 2 5H1Q0 5 0 4Z',
    V: 'M0 0H1V3L1.5 4 2 3V0H3V3L2 5H1L0 3Z',
    W: 'M0 0H1V3L1.5 2 2 3V0H3V5H2L1.5 4 1 5H0Z',
    X: 'M0 0H1V1L1.5 2 2 1V0H3V2L2 2.5 3 3V5H2V4L1.5 3 1 4V5H0V3L1 2.5 0 2Z',
    Y: 'M0 0H1V2H2V0H3V2L2 3V5H1V3L0 2Z',
    Z: 'M0 0H3V2L1 4H3V5H0V3L2 1H0Z',
    1: 'M0 1L1 0H2V4H3V5H0V4H1V2H0Z',
    2: 'M0 1Q0 0 1 0H2Q3 0 3 1V2L2 3H1V4H3V5H0V3L1 2H2V1Z',
    3: 'M0 0H2Q3 0 3 1V2L2.5 2.5 3 3V4Q3 5 2 5H0V4H2V3H1V2H2V1H0Z',
    4: 'M0 0H1V2H2V0H3V5H2V3H0Z',
    5: 'M0 0H3V1H1V2H2Q3 2 3 3V4Q3 5 2 5H0V4H2V3H0Z',
    6: 'M3 1H1V2H2Q3 2 3 3V4Q3 5 2 5H1Q0 5 0 4V1Q0 0 1 0H2Q3 0 3 1ZM1 3V4H2V3Z',
    7: 'M0 0H3V2L2 3V5H1V3L2 2V1H0Z',
    8: 'M0 1Q0 0 1 0H2Q3 0 3 1V2L2.5 2.5 3 3V4Q3 5 2 5H1Q0 5 0 4V3L.5 2.5 0 2ZM1 1V2H2V1ZM1 3V4H2V3Z',
    9: 'M0 1Q0 0 1 0H2Q3 0 3 1V4Q3 5 2 5H1Q0 5 0 4H2V3H1Q0 3 0 2ZM1 1V2H2V1Z',
    '-': 'M0 2H3V3H0Z',
    '.': 'M1 4H2V5H1Z',
    '/': 'M0 4L2 0H3V1L1 5H0Z',
};

export const lcdGlass = `<defs>
    <pattern id="lcd" patternUnits="userSpaceOnUse" width="1" height="1">
        ${rect(0.013, 0.013, 0.974, 0.974, '#ffdd62')}
    </pattern>
</defs>`;

function lcdRow(value: string, x: number, y: number, pitch: number, cells: number) {
    const letters = Array.from(value.toUpperCase());
    const offset = Math.floor((cells - letters.length) / 2);
    return Array.from({ length: cells }, (_, i) => {
        const glyph = letters[i - offset] ?? ' ';
        const path = segments[glyph === '0' ? 'O' : glyph];
        return { glyph, path, x: x + (i + 0.125) * pitch, y, unit: pitch / 4 };
    });
}

export type Cell = ReturnType<typeof lcdRow>[number];

// Count after uppercasing so both the SVG and the backlit display reserve
// space for letters that expand to more than one cell.
export function bredaLayout(sign: BaySign) {
    if (sign.option === 'Inside') {
        const value = ((sign.line ? '-' + sign.line + '- ' : '') + sign.name).toUpperCase();
        const columns = Math.max(16, Array.from(value).length);
        return { width: columns * 56 + 20, height: 108, inside: true, cells: lcdRow(value, 10, 19, 56, columns) };
    }
    const columns = Math.max(12, ...[sign.detail, sign.name].map(label => Array.from(label.toUpperCase()).length));
    const letters = Array.from(sign.line.toUpperCase()).length;
    const start = 50 + letters * 68;
    const cells = [
        ...lcdRow(sign.line, 50, 32.5, 68, letters),
        ...lcdRow(sign.detail, start, 16, 40, columns),
        ...lcdRow(sign.name, start, 84, 40, columns),
    ];
    return { width: start + columns * 40 + 50, height: 150, inside: false, cells };
}

export type BredaLayout = ReturnType<typeof bredaLayout>;

export function lcdFace(measure: Measure, cells: Cell[], interior = false) {
    let row = '';
    for (const { glyph, path, x, y, unit } of cells) {
        row += `<g transform="translate(${x} ${y}) scale(${unit})">${rect(0, 0, 3, 5, interior ? '#633633' : '#372e29')}`;
        if (path) {
            row += `<path d="${path}" fill="url(#lcd)" stroke="#ffbd3a" stroke-opacity=".25" stroke-width=".1" fill-rule="evenodd"/>`;
        } else if (glyph !== ' ') {
            // Unrepresented letters and punctuation still get a full cell.
            row += text(measure, glyph, 1.5, 4.7, 6.1, 3, '#ffdd62', 700, 'middle');
        }
        row += '</g>';
    }
    return row;
}
