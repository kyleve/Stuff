import type { BaySign, View } from './bay-art.ts';
import { indicator } from './breda-surface.ts';
import { brushes, paintCab, reflectGlass, softLayer } from './cab-glass.ts';
import type { Lighting } from './lighting.ts';
import { siemensLayout } from './muni-lrv.ts';

// Seen through the strip of glass below the side sign. Keep the opposite
// windows, grab rails and ceiling lamps out of focus behind the lettering.
function sideWindow(ctx: CanvasRenderingContext2D, panel: View, view: View, siemens: boolean) {
    const { width, height } = panel;
    const { box, horizontal, vertical, screw } = brushes(ctx);
    const depth = view.y + view.height + 100;
    box(view.x, view.y, view.width, view.height, vertical(-130, 100, '#9fa7ad', '#e9eded', '#697578'));
    if (!siemens) {
        for (let y = -128; y < -52; y += 10) {
            box(view.x, y, view.width, 6, vertical(y, 6, '#f7f6ec', '#353c41'));
        }
    }
    box(view.x, -52, view.width, 18, vertical(-52, 18, '#313635', '#151619', '#8b9392', '#121318'));
    box(view.x, -35, view.width, depth, horizontal(0, width, '#20242a', '#40484c', '#111417'));
    box(-48, -32, width + 96, depth, '#0e1013', 36);
    box(-42, -28, width + 84, depth, vertical(-28, 44, '#515453', '#121315', '#363836'), 33);
    box(-39, -25, width + 78, depth, '#07090c', 31);
    ctx.save();
    ctx.beginPath();
    ctx.roundRect(-29, -17, width + 58, depth, 25);
    ctx.clip();
    ctx.translate(-29, height);
    ctx.scale((width + 58) / 680, 1);
    box(0, -height - 20, 680, depth, vertical(0, 340, '#292421', '#656762', '#142632'));
    softLayer(ctx, 680, 550, 3, siemens ? .58 : .88, layer => {
        const { box, vertical, horizontal } = brushes(layer);
        box(0, 0, 680, 110, vertical(0, 110, '#141416', '#97835d', '#332f2a', '#151618'));
        box(0, 30, 680, 13, vertical(30, 13, '#eac790', '#fffff1', '#dbb383'));
        for (const x of [-100, 161, 422]) {
            box(x, 76, 253, 326, '#1b1d20', 34);
            box(x + 12, 89, 229, 289, vertical(90, 280, '#e4d8b9', '#797b7e', '#43474a'), 26);
            box(x + 13, 196, 227, 8, '#272928');
        }
        for (const x of [64, 382, 607]) {
            box(x, 0, 14, 550, horizontal(x, 14, '#130d08', '#9e9276', '#fff4d1', '#49423a', '#19191a'));
            box(x - 6, 30, 26, 6, '#3d3d38');
        }
        box(0, 300, 680, 250, vertical(300, 250, '#14263200', '#142632'));
    });
    box(0, -height - 20, 680, depth, horizontal(0, 680, '#121821c7', '#68758636', '#131f294d', '#02060bcc'));
    ctx.restore();
    box(-6, -6, width + 12, height + 18, vertical(-6, height + 18, '#090b0e', '#323539', '#050507'), 6);
    for (const x of [12, width - 12]) {
        box(x - 5, -18, 10, 18, '#161719');
        screw(x, -10, 2.3);
    }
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

// Sample the SVG in sign coordinates so the lit diodes follow the exact
// text fit and the Muni emblem. A faint continuous image under the lenses
// keeps strokes readable when a phone preview is smaller than the grid.
function matrix(ctx: CanvasRenderingContext2D, view: View, x: number, y: number, width: number, pitch: number) {
    const { box, disk, vertical } = brushes(ctx);
    const scale = ctx.canvas.width / view.width;
    const columns = Math.round(width / pitch);
    const rows = Math.round(96 / pitch);
    const grid = document.createElement('canvas');
    grid.width = columns;
    grid.height = rows;
    const layer = grid.getContext('2d')!;
    layer.imageSmoothingQuality = 'high';
    layer.drawImage(ctx.canvas, (x - view.x) * scale, (y + 9 - view.y) * scale, width * scale, 96 * scale, 0, 0, columns, rows);
    const dots = layer.getImageData(0, 0, columns, rows).data;
    grid.width = 0;
    box(x, 9, width, 96, '#110c0ac2');
    ctx.save();
    for (let j = 0; j < rows; j++) {
        const cy = 9 + (j + .5) * 96 / rows;
        for (let i = 0; i < columns; i++) {
            const cx = x + (i + .5) * width / columns;
            const level = Math.min(1, (dots[4 * (j * columns + i)] - 47) / 127);
            if (level <= 0) {
                ctx.globalAlpha = 1;
                disk(cx, cy, pitch * .36, '#28211c');
            } else {
                ctx.globalAlpha = level;
                disk(cx, cy, pitch * .49, '#ff8d11');
                disk(cx, cy - .14, pitch * .38, '#fff597');
            }
        }
    }
    ctx.restore();
    box(x, 9, width, 8, vertical(9, 8, '#0304039c', '#0c0f1300'));
}

function siemensDisplay(ctx: CanvasRenderingContext2D, sign: BaySign, panel: View, view: View) {
    const { box, vertical, horizontal, disk } = brushes(ctx);
    const { width } = panel;
    const { side, test, inset, amber, header } = siemensLayout(sign);
    if (header) {
        box(0, 0, width, header, vertical(0, header, '#090b11e0', '#0c0d1221', '#1012174b', '#09091064'));
        box(0, 0, width, header, horizontal(0, width, '#090b11', '#090b1100', '#090b1100', '#090b1100', '#090b11'));
    }
    ctx.translate(0, header);
    box(0, 0, width, 9, vertical(0, 9, '#0a0c10', '#070709', '#343533', '#080808'));
    box(0, 105, width, 9, vertical(105, 9, '#080809', '#3a3937', '#09090a', '#0a0c10'));
    if (sign.line) {
        for (const x of [inset - 6, inset + 90]) box(x, 11, 4, 92, horizontal(x, 4, '#101112', '#424140', '#101112'));
        for (let i = 0; i <= 23; i++) {
            box(inset - 2 + i * 4, 11, .8, 92, '#14112a6e');
            box(inset - 2, 11 + i * 4, 92, .8, '#14112a6e');
        }
    }
    // The emblem needs a finer grid to leave space between parallel strokes.
    matrix(ctx, view, amber, header, width - inset - amber, test ? 96 / 36 : 4);
    if (!side) {
        for (const x of [34, width - 34]) marker(ctx, x, test, sign.lighting ?? 'station');
        for (const edge of [4, 110]) {
            for (let x = 0; x < width; x += 2) disk(x, edge, .68, '#000000a8');
        }
    }
}

export function paintElectronic(
    ctx: CanvasRenderingContext2D, sign: BaySign, panel: View, view: View, wall: boolean,
) {
    const { width, height } = panel;
    const siemens = sign.style === 'siemens';
    const side = sign.option === 'Side';
    const light = sign.lighting ?? 'station';
    let crown: Path2D | undefined;
    if (wall) {
        // The cab is behind the editable face already decoded on this canvas.
        ctx.save();
        ctx.beginPath();
        ctx.rect(view.x, view.y, view.width, view.height);
        // Cover the antialiased boundary of the SVG's flat cab so it
        // cannot show through the new curved seal at fractional scales.
        ctx.rect(1, 1, width - 2, height - 2);
        ctx.clip('evenodd');
        if (side) sideWindow(ctx, panel, view, siemens);
        else if (siemens) crown = siemensCab(ctx, panel, view);
        else paintCab(ctx, width, view, light);
        ctx.restore();
    }
    ctx.save();
    ctx.beginPath();
    ctx.rect(0, 0, width, height);
    ctx.clip();
    if (siemens) siemensDisplay(ctx, sign, panel, view);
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
