import type { BayPanel, BaySign } from '../bay/bay-art.ts';
import { indicator } from './breda-surface.ts';
import { brushes, emissionLayer, reflectGlass, softLayer } from '../bay/cab-glass.ts';
import type { Lighting } from '../../rendering/lighting.ts';
import { siemensMatrix } from './siemens-matrix.ts';
import { siemensLayout } from './muni-lrv.ts';

// One reflection crosses the suspended box and the view through the car.
export function sideWindow(ctx: CanvasRenderingContext2D, width: number, light: Lighting) {
    const { box, vertical, horizontal } = brushes(ctx);
    ctx.save();
    ctx.translate(-22, -17);
    ctx.scale((width + 44) / 680, width / 640);
    ctx.beginPath();
    ctx.roundRect(0, 0, 680, 640, 26);
    ctx.clip();
    const tint = light === 'sunset' ? '#ffbc85' : light === 'station' ? '#cbd5d8' : '#a9d5ff';
    const day = light === 'daylight' || light === 'sunset';
    box(0, 0, 680, 640, vertical(0, 300, '#040b1566', tint + '0b', '#2532442c', '#0b172366'));
    box(0, 0, 680, 640, horizontal(0, 680, '#00061355', '#53637419', '#1323340b', '#070d1b44'));
    if (light !== 'studio') {
        softLayer(ctx, 680, 640, 2, day ? .29 : .15, layer => {
            layer.transform(1, -.054, -.06, 1, 0, 18);
            const { box } = brushes(layer);
            box(0, 42, 730, 41, tint + '96');
            for (let x = 0; x < 730; x += 185) {
                box(x, 42, 175, 3, tint);
                box(x, 213, 175, 7, '#fff7db');
                box(x, 224, 175, 2, '#fff7db');
            }
            for (const x of [87, 314, 562]) {
                box(x, -30, 26, 712, '#11171d');
                box(x + 24, -30, 3, 712, tint);
            }
        });
    }
    ctx.restore();
}

function marker(ctx: CanvasRenderingContext2D, x: number, red: boolean, light: Lighting) {
    const { box, horizontal, vertical, halo, disk } = brushes(ctx);
    const color = red ? '#ff150c' : '#ff7200';
    const hot = red ? '#ff826a' : '#fff59d';
    box(x - 18, 12, 36, 90, horizontal(x - 18, 36, '#514745', '#060607', '#36312b'), 4);
    box(x - 16, 13, 32, 87, '#120c0b', 4);
    box(x - 12, 19, 24, 76, vertical(19, 76, color, hot, hot, color), 2);
    for (let y = 21; y < 95; y += 4) {
        for (let column = -10; column <= 10; column += 4) disk(x + column, y, 1.55, red ? '#ffa396' : '#fffed0');
    }
    ctx.save();
    ctx.globalCompositeOperation = 'lighter';
    ctx.globalAlpha = light === 'daylight' ? .15 : light === 'studio' ? .25 : .64;
    for (const y of [29, 57, 85]) halo(x, y, 48, color, color + '55', color + '00');
    ctx.restore();
}

function matrix(ctx: CanvasRenderingContext2D, sign: BaySign) {
    const { box, disk, vertical } = brushes(ctx);
    const { x, pitch, columns, rows, levels } = siemensMatrix(sign);
    const width = columns * pitch;
    ctx.save();
    ctx.translate(x, 9);
    box(0, 0, width, 96, '#100e0e');
    for (let j = 0; j < rows; j++) {
        const cy = (j + .5) * pitch;
        for (let i = 0; i < columns; i++) {
            const cx = (i + .5) * pitch;
            if (!levels[j * columns + i]) {
                disk(cx, cy, pitch * .35, '#1d1917');
                continue;
            }
            disk(cx, cy, pitch * .71, '#ff75004a');
            disk(cx, cy, pitch * .48, '#ff8d11');
            disk(cx, cy, pitch * .36, '#fff597');
        }
    }
    box(0, 0, width, 8, vertical(0, 8, '#0304039c', '#0c0f1300'));
    ctx.restore();
}

function siemensDisplay(ctx: CanvasRenderingContext2D, sign: BaySign, width: number) {
    const { box, vertical, horizontal, disk } = brushes(ctx);
    const { side, test, inset, header } = siemensLayout(sign);
    if (header) {
        box(0, 0, width, header, vertical(0, header, '#090b11e0', '#0c0d1221', '#1012174b', '#09091064'));
        box(0, 0, width, header, horizontal(0, width, '#090b11', '#090b1100', '#090b1100', '#090b1100', '#090b11'));
    }
    ctx.translate(0, header);
    box(0, 0, width, 9, vertical(0, 9, '#0a0c10', '#070709', '#343533', '#080808'));
    box(0, 105, width, 9, vertical(105, 9, '#080809', '#3a3937', '#09090a', '#0a0c10'));
    if (sign.line) {
        for (const x of [inset + 3, inset + 82]) box(x, 20, 3, 74, horizontal(x, 3, '#101112', '#424140', '#101112'));
        for (let i = 1; i < 24; i++) {
            box(inset + 8 + i * 3, 21, .45, 72, '#120b4059');
            box(inset + 8, 21 + i * 3, 72, .45, '#120b4059');
        }
    }
    matrix(ctx, sign);
    if (!side) {
        for (const x of [34, width - 34]) marker(ctx, x, test, sign.lighting ?? 'station');
        for (const edge of [4, 110]) {
            for (let x = 0; x < width; x += 2) disk(x, edge, .68, '#000000a8');
        }
    }
}

function colorScreen(ctx: CanvasRenderingContext2D, width: number, side: boolean, light: Lighting) {
    const inset = side ? 16 : 52;
    const lamp = emissionLayer(ctx);
    const { box, vertical } = brushes(ctx);
    const spread = { station: .27, daylight: .065, sunset: .18, night: .4, studio: .11 }[light];
    // The incoming artwork contains only the route disc and lettering.
    // Diffuse it before adding the cover glass or the red marker lights.
    lamp.drawImage(ctx.canvas, 0, 0, width, 150);
    for (const pitch of [5, 18]) {
        softLayer(lamp, width, 150, pitch, spread, layer => {
            layer.drawImage(ctx.canvas, 0, 0, width, 150);
        }, 'lighter');
    }
    lamp.fillStyle = '#04050a49';
    for (let y = 7; y < 143; y += 2) lamp.fillRect(inset, y, width - inset * 2, .53);
    lamp.fillStyle = '#06091433';
    for (let x = inset; x < width - inset; x += 2) lamp.fillRect(x, 7, .39, 136);
    box(0, 0, width, 150, '#101117');
    box(inset, 7, width - inset * 2, 136, vertical(7, 136, '#090a0c', '#282427', '#1b1919'), 2);
    if (!side) {
        for (const x of [26, width - 26]) {
            indicator(lamp, x, 36, light);
            indicator(lamp, x, 114, light);
        }
    }
    return lamp.canvas;
}

export function paintElectronic(ctx: CanvasRenderingContext2D, sign: BaySign, panel: BayPanel) {
    const { width, height } = panel;
    const side = sign.option === 'Side';
    const light = sign.lighting ?? 'station';
    if (sign.style === 'breda-color') return colorScreen(ctx, width, side, light);

    ctx.save();
    ctx.beginPath();
    ctx.rect(0, 0, width, height);
    ctx.clip();
    ctx.save();
    siemensDisplay(ctx, sign, width);
    ctx.restore();
    if (!side) {
        // The car number and the LED panel sit behind one curved pane.
        ctx.translate(-32, -32);
        ctx.scale(1, (height + 47) / 150);
        ctx.globalAlpha = .62;
        reflectGlass(ctx, width + 64, light);
    }
    ctx.restore();
}
