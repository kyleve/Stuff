import { wormPath, type BaySign } from '../bay/bay-art.ts';
import { fontFamily } from '../sign-layout.ts';
import { siemensLayout } from './muni-lrv.ts';

// Both sets of lenses read the plain letter mask. Sampling a finished sign
// would turn reflections and the glow of neighboring lamps into extra LEDs.
export function siemensMatrix(sign: BaySign) {
    const {
        amber, pitch, columns, rows, header, name, nameWidth, test, size, baseline, center, spacing,
    } = siemensLayout(sign);
    const grid = document.createElement('canvas');
    grid.width = columns;
    grid.height = rows;
    const mask = grid.getContext('2d')!;
    mask.scale(1 / pitch, 1 / pitch);
    mask.translate(-amber, -9);
    mask.font = '700 ' + size + 'px ' + fontFamily;
    mask.letterSpacing = spacing + 'px';
    mask.textAlign = 'center';
    mask.fillText(name, center, baseline, nameWidth);
    if (test) {
        mask.translate(amber + 9, 18);
        mask.scale(.36, .36);
        mask.fill(new Path2D(wormPath));
    }
    const pixels = mask.getImageData(0, 0, columns, rows).data;
    grid.width = 0;
    const levels = new Float32Array(rows * columns);
    for (let i = 0; i < levels.length; i++) levels[i] = pixels[4 * i + 3] >= 150 ? 1 : 0;
    return { x: amber, y: header + 9, columns, rows, pitch, route: '', levels };
}
