import { bartMatrix, windshieldPath } from './bart-displays.ts';
import type { BaySign, View } from '../bay/bay-art.ts';
import { brushes, softLayer } from '../bay/cab-glass.ts';
import { random } from '../../rendering/geometry.ts';
import type { Lighting } from '../../rendering/lighting.ts';

const spill: Record<Lighting, number> = { station: .9, daylight: .34, sunset: .64, night: 1.25, studio: .5 };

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

function lamps(ctx: CanvasRenderingContext2D, sign: BaySign, light: Lighting) {
    const matrix = bartMatrix(sign);
    const { x, y, columns, rows, pitch, route } = matrix;
    const width = columns * pitch;
    const height = rows * pitch;
    const { box, disk, vertical, horizontal } = brushes(ctx);
    const cells = lampCoverage(matrix);
    const rand = random(721);
    const model = sign.view === 'model';
    // The 3D train scatters light in front of the lenses, so leave
    // the extra glow off the texture that sits behind them.
    const source = model ? null : document.createElement('canvas').getContext('2d');
    if (source) {
        source.canvas.width = columns;
        source.canvas.height = rows;
    }
    ctx.save();
    ctx.translate(x, y);
    const colors = model ? ['#090d11', '#12151a', '#0c0e13']
        : route ? ['#11171e', '#252931', '#232829'] : ['#1b090c', '#3e1119', '#260c13'];
    box(0, 0, width, height, vertical(0, height, ...colors));
    for (let j = 0; j < rows; j++) {
        for (let i = 0; i < columns; i++) {
            const cx = pitch * (i + .5), cy = pitch * (j + .5);
            const tile = route && i < rows;
            const amount = tile ? 1 : cells[j * columns + i];
            disk(cx, cy, pitch * .45, '#00000061');
            disk(cx, cy, pitch * .35, model ? '#211f1e' : route ? '#424045' : '#511920');
            if (!amount) continue;
            const color = tile ? route : route ? '#ff8616' : '#ff101b';
            ctx.globalAlpha = amount * (.92 + .08 * rand());
            if (source) {
                source.globalAlpha = ctx.globalAlpha;
                source.fillStyle = color;
                source.fillRect(i, j, 1, 1);
            }
            disk(cx, cy, pitch * .48, color);
            disk(cx, cy, pitch * .34, tile ? '#eeffff30' : route ? '#ffdf87' : '#ffaf91');
            disk(cx, cy - .1 * pitch, pitch * .18, tile ? '#ffffff31' : '#fffad9');
            ctx.globalAlpha = 1;
        }
    }
    if (source) {
        for (const [blur, alpha] of [[pitch, .67], [pitch * 3, .54], [pitch * 8, .41]]) {
            softLayer(ctx, width, height, blur, alpha * spill[light] * (route ? .64 : 1), layer => {
                layer.drawImage(source.canvas, 0, 0, width, height);
            }, 'lighter');
        }
        source.canvas.width = 0;
    }
    box(0, 0, width, 5, vertical(0, 5, '#00000047', '#00000000'));
    if (!route && light !== 'studio') {
        ctx.globalAlpha = light === 'daylight' ? .5 : light === 'night' ? .08 : .27;
        box(0, 0, width, height, horizontal(0, width, '#b4806e', '#75615d15', '#4c3b3d0c', '#c4b8c5'));
    }
    ctx.restore();
}

function cab(ctx: CanvasRenderingContext2D, view: View, light: Lighting, wall: boolean) {
    const { box, line, disk, vertical, horizontal, screw } = brushes(ctx);
    if (wall) {
        // The sign sits behind the same pane as the cab on the right of a D car.
        box(-154, -64, 987, 15, vertical(-64, 15, '#0b0b0e', '#22222a', '#04060b', '#06080f'));
        box(-132, -49, 963, 15, vertical(-49, 15, '#77839a26', '#07070f00'));
        box(-25, -9, 786, 115, '#101620', 13);
        box(-19, -5, 774, 104, vertical(-4, 104, '#353944', '#0b1015', '#0d1119', '#45444a'), 11);
        for (const x of [-10, 746]) {
            for (const y of [6, 81]) screw(x, y, 2.4);
        }
        if (view.y + view.height > 144) {
            box(-13, 144, 801, 470, vertical(144, 470, '#141921', '#0a1420', '#1d3041'), 30);
            box(2, 159, 767, 370, horizontal(2, 767, '#1a2b3b', '#222c36', '#324055', '#161922'), 23);
            for (const x of [36, 72, 307, 345, 563, 678, 693]) {
                box(x, 159, 15, 367, horizontal(x, 15, '#0a1014ad', '#04070984', '#949d903c'));
            }
            box(-14, 145, 799, 530, vertical(145, 530, '#060b13d9', '#11203137', '#181f2e56', '#1f2c3f'), 28);
        }
    }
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
    if (light !== 'studio') line(8, 4, 728, 4, '#f8f6ee32', .7);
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

function cabinet(ctx: CanvasRenderingContext2D, view: View, light: Lighting, wall: boolean) {
    const { box, line, vertical, horizontal, screw, disk } = brushes(ctx);
    if (wall) {
        // Keep the ceiling shadow off the white platform number in the SVG.
        ctx.save();
        ctx.beginPath();
        ctx.rect(view.x, view.y, view.width, view.height);
        ctx.rect(0, 0, 500, 182);
        ctx.clip('evenodd');
        box(view.x, -158, view.width, 493, vertical(-158, 493, '#261b1700', '#25121794', '#201313cd', '#180f1500'));
        ctx.save();
        ctx.translate(247, 1);
        ctx.scale(1, .43);
        ctx.globalAlpha = spill[light] * .74;
        brushes(ctx).halo(0, 0, 286, '#e81b14c2', '#ec1c1347', '#d7131800');
        ctx.restore();
        for (const x of [82, 418]) {
            box(x - 7, -40, 14, 45, horizontal(x - 7, 14, '#111014', '#61574a', '#201d1d', '#16131a'));
            for (const y of [-43, -10]) {
                box(x - 17, y, 34, 8, vertical(y, 8, '#716657', '#3e3731', '#111014'));
                for (const edge of [x - 13, x + 13]) screw(edge, y + 3, 1.6);
            }
        }
        ctx.fillStyle = horizontal(0, 500, '#403932', '#baad96', '#756652', '#e1cbab', '#362d22');
        ctx.fill(new Path2D('M0 181H500L481 194H19Z'));
        box(19, 193, 462, 1, '#19171a');
        ctx.restore();
    }
    // The rolled edge shadows the two latch plates, leaving the screen clear.
    box(0, 0, 500, 15, vertical(0, 15, '#9f9682', '#302528', '#181114', '#080608'));
    box(0, 15, 500, 17, vertical(15, 17, '#030203e3', '#09070748', '#241c1800'));
    for (const x of [0, 495]) {
        box(x, 0, 5, 181, horizontal(x, 5, '#7f756c', '#302726', '#0b0a0a'));
    }
    for (const x of [103, 397]) {
        box(x - 14, 19, 28, 10, '#06060898', 2);
        box(x - 13, 19, 26, 9, vertical(19, 9, '#322e2c', '#141315', '#0d0b0d'), 1);
        screw(x, 23.5, 2.7);
    }
    disk(250, 23.5, 2.6, '#07060a');
    disk(249, 22.6, .58, '#dcdab4a0');
    line(22, 161.5, 478, 161.5, '#e6c7a942', .8);
    line(0, 180, 500, 180, '#0b090a', 1.4);
    box(0, 181, 500, 1, horizontal(0, 500, '#383133', '#c5b9ae', '#4d4742', '#aba093'));
}

export function paintBartDisplay(
    ctx: CanvasRenderingContext2D, sign: BaySign, panel: View, view: View, wall: boolean,
) {
    const light = sign.lighting ?? 'station';
    ctx.save();
    if (!wall) {
        ctx.beginPath();
        ctx.rect(0, 0, panel.width, panel.height);
        ctx.clip();
    }
    const train = sign.style === 'bart-vehicle';
    if (train) cab(ctx, view, light, wall);
    else cabinet(ctx, view, light, wall);
    lamps(ctx, sign, light);
    if (train && sign.view !== 'model' && light !== 'studio') windshieldReflection(ctx, light);
    ctx.restore();
}
