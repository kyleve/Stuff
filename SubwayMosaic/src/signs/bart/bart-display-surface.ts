import { bartMatrix, windshieldPath } from './bart-displays.ts';
import type { BaySign } from '../bay/bay-art.ts';
import { brushes, softLayer } from '../bay/cab-glass.ts';
import { random } from '../../rendering/geometry.ts';
import type { Lighting } from '../../rendering/lighting.ts';

// Resolve coverage once at four samples per axis on each diode. Sampling
// the exported bitmap would change which lamps light up with every crop.
export function lampCoverage(matrix: ReturnType<typeof bartMatrix>) {
    const { x, y, pitch, columns, rows, lines, family } = matrix;
    const canvas = document.createElement('canvas');
    canvas.width = columns * 4;
    canvas.height = rows * 4;
    const mask = canvas.getContext('2d')!;
    mask.scale(4 / pitch, 4 / pitch);
    mask.translate(-x, -y);
    mask.textAlign = 'center';
    if (matrix.spacing) mask.letterSpacing = matrix.spacing + 'px';
    for (const line of lines) {
        mask.font = matrix.weight + ' ' + line.size + 'px ' + family;
        mask.fillText(line.value, line.center, line.baseline, line.maxWidth);
    }
    const pixels = mask.getImageData(0, 0, canvas.width, canvas.height).data;
    const cells = new Float32Array(rows * columns);
    for (let j = 0; j < canvas.height; j++) {
        for (let i = 0; i < canvas.width; i++) {
            cells[(j >> 2) * columns + (i >> 2)] += pixels[4 * (j * canvas.width + i) + 3] / (255 * 16);
        }
    }
    canvas.width = 0;
    return cells.map(area => Math.min(1, Math.max(0, (area - .11) * 1.8)));
}

export function trainLamps(ctx: CanvasRenderingContext2D, sign: BaySign) {
    const matrix = bartMatrix(sign);
    const { x, y, columns, rows, pitch, route } = matrix;
    const width = columns * pitch;
    const height = rows * pitch;
    const { box, disk, vertical } = brushes(ctx);
    const cells = lampCoverage(matrix);
    const rand = random(721);
    ctx.save();
    ctx.translate(x, y);
    box(0, 0, width, height, vertical(0, height, '#090d11', '#12151a', '#0c0e13'));
    // In 3D the route light sits over the lenses. Give the same dot grid
    // a colored backing when the browser only has the artwork to draw.
    if (!sign.view) box(0, 0, height, height, route);
    for (let j = 0; j < rows; j++) {
        for (let i = 0; i < columns; i++) {
            const cx = pitch * (i + .5), cy = pitch * (j + .5);
            const tile = i < rows;
            const amount = tile ? 1 : cells[j * columns + i];
            disk(cx, cy, pitch * .45, '#00000061');
            disk(cx, cy, pitch * .35, '#211f1e');
            if (!amount) continue;
            const color = tile ? route : '#ff8616';
            ctx.globalAlpha = amount * (.92 + .08 * rand());
            disk(cx, cy, pitch * .48, color);
            disk(cx, cy, pitch * .34, tile ? '#eeffff30' : '#ffdf87');
            disk(cx, cy - .1 * pitch, pitch * .18, tile ? '#ffffff31' : '#fffad9');
            ctx.globalAlpha = 1;
        }
    }
    box(0, 0, width, 5, vertical(0, 5, '#00000047', '#00000000'));
    ctx.restore();
}

export function trainFace(ctx: CanvasRenderingContext2D, sign: BaySign) {
    const { box, line, disk, vertical, screw } = brushes(ctx);
    box(0, 0, 736, 88, vertical(0, 88, '#353b44', '#0a0b10', '#151b20', '#0a0b0e', '#282f39'), 5);
    box(4, 4, 728, 80, '#09090d', 5);
    box(8, 8, 720, 72, vertical(8, 72, '#14151b', '#090909', '#444443'), 4);
    for (let i = 4; i < 735; i += 1.9) {
        for (const y of [2, 86]) disk(i, y, .62, '#040608bc');
    }
    line(8, 83, 727, 83, '#bac5d045', .75);
    for (const x of [5, 731]) {
        for (const y of [7, 81]) screw(x, y, 1.45);
    }
    if (sign.lighting !== 'studio') line(8, 4, 728, 4, '#f8f6ee32', .7);
    trainLamps(ctx, sign);
}

export function windshieldReflection(ctx: CanvasRenderingContext2D, light: Lighting) {
    const { box, vertical } = brushes(ctx);
    ctx.save();
    ctx.clip(new Path2D(windshieldPath));
    ctx.translate(-156, -196);
    const day = light === 'daylight', evening = light === 'sunset';
    const tint = day ? '#88b2d7' : evening ? '#ffa979' : '#4d6586';
    ctx.globalAlpha = day || evening ? .45 : light === 'station' ? .28 : .14;
    box(0, 0, 1132, 1680, vertical(0, 1680, tint, tint + '79', tint + '3d', tint));
    ctx.globalAlpha = 1;
    // A curved reflection continues over the edge of the display and
    // down the windshield. Keep it fixed when the export reveals more glass.
    softLayer(ctx, 1132, 1680, 3, day || evening ? .4 : .23, layer => {
        const { box, horizontal } = brushes(layer);
        layer.fillStyle = '#060d17';
        layer.fill(new Path2D('M0 828Q407 413 1132 289V360Q642 377 0 990Z'));
        for (const x of [30, 72, 184, 568, 690, 951]) {
            box(x, 0, 44, 1680, horizontal(x, 44, '#c7e2f117', '#e3f1ff56', '#def2ff16'));
        }
        if (day || evening) {
            layer.lineWidth = 3;
            layer.strokeStyle = '#0b0d13';
            layer.stroke(new Path2D('M-20 782Q494 300 1144 134M-12 854Q543 338 1132 198M669 289L703 1634'));
            layer.fillStyle = '#edfaff66';
            layer.fill(new Path2D('M684 591Q976 400 1120 435V1486H752Z'));
        } else {
            layer.fillStyle = '#fffaddcf';
            layer.fill(new Path2D('M31 65L327 142 326 150 25 87Z M335 145L559 200 560 205 335 153Z M633 254L855 155 858 163 637 260Z M865 151L1102 43 1100 66 866 159Z'));
            layer.fillStyle = '#ead19d47';
            layer.fill(new Path2D('M-10 50L529 177 500 175 0 87Z M-10 106L452 208 417 210 0 145Z M813 97L1075 12 1093 18 835 98Z'));
        }
    });
    ctx.restore();
}
