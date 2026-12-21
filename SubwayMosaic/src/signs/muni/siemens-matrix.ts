import { wormPath, type BaySign } from '../bay/bay-art.ts';
import type { Lighting } from '../../rendering/lighting.ts';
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

const exposure: Record<Lighting, number> = { station: .52, daylight: .16, sunset: .35, night: .78, studio: .26 };

// Each lit lens scatters light across the cover glass. Stamp the falloff
// in LED spacings so a larger export doesn't change the reach of the light.
export function siemensSpill(matrix: ReturnType<typeof siemensMatrix>, light: Lighting = 'station') {
    const { columns, rows, levels } = matrix;
    const spot = document.createElement('canvas');
    const scale = 2;
    const radius = 5 * scale;
    spot.width = spot.height = radius * 2;
    const lamp = spot.getContext('2d')!;
    const glow = lamp.createRadialGradient(radius, radius, 0, radius, radius, radius);
    glow.addColorStop(0, '#ff811425');
    glow.addColorStop(.2, '#ff79051a');
    glow.addColorStop(.4, '#ff780008');
    glow.addColorStop(.7, '#ff720003');
    glow.addColorStop(1, '#ff720000');
    lamp.fillStyle = glow;
    lamp.fillRect(0, 0, spot.width, spot.height);
    const glass = document.createElement('canvas');
    glass.width = columns * scale;
    glass.height = rows * scale;
    const ctx = glass.getContext('2d')!;
    ctx.globalCompositeOperation = 'lighter';
    ctx.globalAlpha = exposure[light];
    for (let i = 0; i < levels.length; i++) {
        if (!levels[i]) continue;
        const x = (i % columns + .5) * scale;
        const y = (Math.floor(i / columns) + .5) * scale;
        ctx.drawImage(spot, x - radius, y - radius);
    }
    return glass;
}
