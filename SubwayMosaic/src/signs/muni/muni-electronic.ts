import type { BaySign, View } from '../bay/bay-art.ts';
import { emissionLayer, indicator } from './breda-surface.ts';
import { brushes, reflectGlass, softLayer } from '../bay/cab-glass.ts';
import type { Lighting } from '../../rendering/lighting.ts';
import { ledSpill } from '../bay/led-spill.ts';
import { siemensMatrix } from './siemens-matrix.ts';
import { siemensLayout } from './muni-lrv.ts';

// One reflection crosses the suspended box and the view through the car.
// Use the same artwork on the pane in front of the 3D display.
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

// The scarlet moulding follows the crown of the cab, then turns down both
// pillars. Use the same contour for the lacquer, glints and rubber seal.
function siemensCab(ctx: CanvasRenderingContext2D, panel: View, view: View) {
    const { width, height } = panel;
    const { box, vertical, horizontal } = brushes(ctx);
    const depth = view.y + view.height + 130;
    box(view.x, view.y, view.width, view.height, vertical(-160, 310, '#a3acb5', '#edf1f4', '#7b8386'));
    const crown = new Path2D();
    crown.moveTo(-21, depth);
    crown.lineTo(-32, 41);
    crown.quadraticCurveTo(-32, -2, 20, -11);
    crown.bezierCurveTo(width * .23, -38, width * .77, -38, width - 20, -11);
    crown.quadraticCurveTo(width + 32, -2, width + 32, 41);
    crown.lineTo(width + 21, depth);
    ctx.lineCap = 'round';
    const paint = (size: number, color: string | CanvasGradient) => {
        ctx.strokeStyle = color;
        ctx.lineWidth = size;
        ctx.stroke(crown);
    };
    paint(61, '#57251d');
    paint(59, horizontal(-61, width + 122, '#751109', '#fa2815', '#ff765a', '#be170c', '#ed2012', '#830900'));
    paint(56, vertical(-58, 97, '#ff8766', '#ff3f26', '#f22210', '#d40c08'));
    paint(51, horizontal(-61, width + 122, '#4d0003bd', '#ffb5934c', '#d0180600', '#fb6f3914', '#f90c0112', '#5f00038a'));
    paint(44, vertical(-56, 86, '#ffe3b9a6', '#ff422300', '#a8050200', '#67050064'));
    paint(34, horizontal(-52, width + 104, '#6c0902b0', '#b612077a', '#fd644524', '#df270290', '#770500dd'));
    paint(19, '#800800');
    paint(15, '#2b0c0b');
    paint(12, '#454545');
    paint(10, '#050609');
    ctx.fillStyle = '#090b11';
    ctx.fill(crown);
    for (const x of [-56, width + 53]) {
        box(x, 28, 3, depth, vertical(28, 160, '#fff4ea00', '#ffd3a36b', '#ffbaa817', '#f58e6700'));
    }
    if (view.y + view.height > height + 15) windshield(ctx, width, height + 15, depth);
    return crown;
}

function windshield(ctx: CanvasRenderingContext2D, width: number, y: number, depth: number) {
    const { box, vertical, horizontal, line, disk } = brushes(ctx);
    box(-20, y, width + 40, depth, '#383a3c', 36);
    box(-19, y + 2, width + 38, depth, '#050607', 35);
    box(-13, y + 8, width + 26, depth, horizontal(0, width, '#1b2730', '#64767c', '#4d585e', '#1b272f'), 30);
    ctx.save();
    ctx.translate(0, y + 8);
    ctx.scale(width / 700, 1);
    softLayer(ctx, 700, 510, 5, .62, layer => {
        const { box, vertical } = brushes(layer);
        box(0, 20, 700, 490, vertical(20, 490, '#181c1f', '#393b38', '#0b151d'));
        for (const x of [21, 184, 401, 575]) {
            box(x, 55, 122, 294, vertical(55, 294, '#fff8df', '#73797a', '#403937'), 21);
            box(x, 192, 122, 6, '#2a2220');
        }
    });
    box(0, 312, 700, 210, vertical(312, 210, '#18232d00', '#192631'));
    box(0, 521, 700, depth, '#192631');
    ctx.translate(350, 0);
    box(-334, 0, 668, 138, vertical(0, 138, '#020407b6', '#93a2a3c5', '#738284d8'));
    box(-334, 136, 668, 4, '#22272ac4');
    line(220, 69, 238, 419, '#12181d', 7);
    line(219, 73, 236, 396, '#606a71', 1);
    line(234, 262, 43, 568, '#0a0e11', 13);
    line(224, 258, 31, 551, '#191d20', 5);
    disk(231, 259, 13, '#0d1114');
    disk(230, 258, 7, '#3f4344');
    box(-350, 544, 700, 55, vertical(544, 55, '#0c0c12', '#383c3e', '#0b0c0d'));
    box(15, 540, 58, 38, vertical(540, 38, '#575b5a', '#181918', '#050508'), 13);
    disk(43, 556, 11, '#07080a');
    disk(43, 556, 7, '#3f4344');
    box(-350, 599, 700, depth, vertical(599, 94, '#101015', '#24262a', '#18191b'));
    ctx.restore();
    ctx.save();
    ctx.translate(width / 2, y + 8);
    box(-29, 0, 58, 10, '#151918', 3);
    box(-18, 5, 36, 23, vertical(5, 23, '#202124', '#838786', '#2e3338'), 8);
    disk(0, 18, 9, '#151b1c');
    disk(-2, 16, 3, '#79919c');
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
    const grid = siemensMatrix(sign);
    const { x, pitch, columns, rows, levels } = grid;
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
    // In the model the same light sits in front of the raised lenses.
    if (sign.view !== 'model') {
        ctx.globalCompositeOperation = 'lighter';
        ctx.drawImage(ledSpill(grid, sign.lighting), 0, 0, width, 96);
        ctx.globalCompositeOperation = 'source-over';
    }
    box(0, 0, width, 8, vertical(0, 8, '#0304039c', '#0c0f1300'));
    ctx.restore();
}

function siemensDisplay(ctx: CanvasRenderingContext2D, sign: BaySign, panel: View) {
    const { box, vertical, horizontal, disk } = brushes(ctx);
    const { width } = panel;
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

export function paintElectronic(
    ctx: CanvasRenderingContext2D, sign: BaySign, panel: View, view: View, wall: boolean,
) {
    const { width, height } = panel;
    const siemens = sign.style === 'siemens';
    const side = sign.option === 'Side';
    const light = sign.lighting ?? 'station';
    if (!siemens && sign.view === 'model') return colorScreen(ctx, width, side, light);
    let crown: Path2D | undefined;
    if (wall && !side && siemens) {
        // The cab is behind the editable face already decoded on this canvas.
        ctx.save();
        ctx.beginPath();
        ctx.rect(view.x, view.y, view.width, view.height);
        // Cover the antialiased boundary of the SVG's flat cab so it
        // cannot show through the new curved seal at fractional scales.
        ctx.rect(1, 1, width - 2, height - 2);
        ctx.clip('evenodd');
        crown = siemensCab(ctx, panel, view);
        ctx.restore();
    }
    ctx.save();
    ctx.beginPath();
    ctx.rect(0, 0, width, height);
    ctx.clip();
    if (siemens) siemensDisplay(ctx, sign, panel);
    else {
        const { box, vertical, horizontal } = brushes(ctx);
        if (!side) {
            for (const x of [26, width - 26]) {
                box(x - 25, 0, 50, 150, horizontal(x - 25, 50, '#151517', '#2b2826', '#100e0d'));
                indicator(ctx, x, 36, light);
                indicator(ctx, x, 114, light);
            }
        }
        const edge = side ? 16 : 52;
        box(edge, 7, width - edge * 2, 136, vertical(7, 136, '#00000064', '#ffe9cd07', '#ffe1ae08', '#1b161023'));
        for (let y = 8; y < 143; y += 2) box(edge, y, width - edge * 2, .42, '#281c1542');
    }
    ctx.restore();
    if (wall && side) sideWindow(ctx, width, light);
    if (siemens && !side) {
        // The car number and the LED panel sit behind one curved pane.
        ctx.save();
        if (crown) ctx.clip(crown);
        else {
            ctx.beginPath();
            ctx.rect(0, 0, width, height);
            ctx.clip();
        }
        ctx.translate(-32, -32);
        ctx.scale(1, (height + 47) / 150);
        ctx.globalAlpha = .62;
        reflectGlass(ctx, width + 64, light);
        ctx.restore();
    }
}
