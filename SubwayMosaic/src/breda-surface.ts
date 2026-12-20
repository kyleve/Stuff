import type { BayPanel, BaySign, View } from './bay-art.ts';
import { brushes, paintCab, reflectGlass, softLayer } from './cab-glass.ts';
import { random } from './geometry.ts';
import type { Lighting } from './lighting.ts';
import { bredaFront, type Cell } from './muni-displays.ts';
import { fontFamily } from './sign-layout.ts';

function modules(ctx: CanvasRenderingContext2D, cells: Cell[], day: boolean) {
    const { box, vertical } = brushes(ctx);
    const rand = random(927);
    const colors = day ? ['#223332', '#31423e', '#2b3633'] : ['#342924', '#482e24', '#362522'];
    for (const { x, y, unit } of cells) {
        const width = 3 * unit;
        const height = 5 * unit;
        box(x - 3, y - 3, width + 6, height + 6, '#00000099', 1.5);
        box(x - 2, y - 2, width + 4, height + 4, day ? '#3c4441' : '#312820', 1);
        box(x - 1, y - 1, width + 2, height + 2, '#121514', .9);
        box(x, y, width, height, vertical(y, height, ...colors), .7);
        box(x, y, width, height, 'rgba(228,174,123,' + rand() * .058 + ')');
        for (let column = 0; column < 3; column++) {
            for (let row = 0; row < 5; row++) {
                box(x + column * unit + .28, y + row * unit + .28, unit - .56, unit - .56,
                    rand() > .5 ? '#ffe9980c' : '#1210091a');
            }
        }
        for (const edge of [x, x + width - 4]) {
            box(edge, y - 1.4, 3, .45, '#bbb08e6e');
            box(edge, y + height + 1.1, 3, .42, '#b596835a');
        }
    }
}

const bloom: Record<Lighting, number> = { station: .8, daylight: .065, sunset: .38, night: .98, studio: .25 };

function backlight(ctx: CanvasRenderingContext2D, cells: Cell[], width: number, light: Lighting) {
    const day = light === 'daylight';
    const rand = random(471);
    const colors = day ? ['#bdaf58', '#f0d477', '#c4b160'] : ['#ffba42', '#ffe895', '#ffce67'];
    const lit = cells.filter(cell => cell.glyph !== ' ').map(cell => ({
        ...cell, shape: cell.path ? new Path2D(cell.path) : undefined,
    }));
    function letters(layer: CanvasRenderingContext2D, seams: boolean) {
        const { box, vertical } = brushes(layer);
        layer.font = '700 6.1px ' + fontFamily;
        layer.textAlign = 'center';
        for (const { x, y, unit, shape, glyph } of lit) {
            layer.save();
            layer.translate(x, y);
            layer.scale(unit, unit);
            layer.fillStyle = colors[1];
            if (!shape) {
                layer.fillText(glyph, 1.5, 4.7, 3);
            } else if (!seams) {
                layer.fill(shape, 'evenodd');
            } else {
                layer.clip(shape, 'evenodd');
                box(0, 0, 3, 5, day ? '#817535' : '#ba740e');
                layer.globalAlpha = .84 + rand() * .15;
                const lamp = vertical(0, 5, ...colors);
                for (let i = 0; i < 3; i++) {
                    for (let j = 0; j < 5; j++) {
                        box(i + .014, j + .014, .972, .972, lamp, .024);
                        box(i + .08, j + .07, .84, .86, day ? '#ffe09716' : '#fffde238', .04);
                    }
                }
            }
            layer.restore();
        }
    }
    letters(ctx, true);
    // Scatter only the illuminated shapes. A tight halo softens individual
    // segments while a second, wider halo lights the neighboring cells.
    softLayer(ctx, width, 150, 4, bloom[light] * .63, layer => letters(layer, false), 'lighter');
    softLayer(ctx, width, 150, 16, bloom[light] * .37, layer => letters(layer, false), 'lighter');
}

export function indicator(ctx: CanvasRenderingContext2D, x: number, y: number, light: Lighting) {
    const { disk, vertical, line, halo } = brushes(ctx);
    const red = y === 36;
    const hot = red && (light === 'station' || light === 'night');
    const colors = hot ? ['#fff4d6', '#fffaa6', '#fc321d', '#e90702', '#6d0305']
        : red ? ['#f26644', '#c22b1e', '#5c1115', '#300d0f'] : ['#fff286', '#ffc349', '#d47705', '#833b04'];
    disk(x + 1, y + 2, 20, '#000000bb');
    disk(x, y, 20, vertical(y - 20, 40, '#666767', '#131617', '#050507', '#67635a'));
    disk(x, y, 19, '#070609');
    disk(x, y, 16.8, '#29282a');
    disk(x, y, 15.6, '#090707');
    halo(x, y, 14.6, ...colors);
    for (let i = -12; i <= 12; i += 2) {
        const half = Math.sqrt(14 * 14 - i * i);
        line(x - half, y + i, x + half, y + i, hot ? '#55050335' : '#42110680', .74);
        line(x + i, y - half, x + i, y + half, '#fffde563', .47);
    }
    for (const radius of [8, 11, 13]) {
        ctx.beginPath();
        ctx.arc(x, y, radius, 0, Math.PI * 2);
        ctx.strokeStyle = '#ffb67977';
        ctx.lineWidth = .42;
        ctx.stroke();
    }
    ctx.save();
    ctx.globalCompositeOperation = 'lighter';
    const tint = red ? '#ff1f11' : '#ff850e';
    for (const radius of [19, 39, 82]) {
        ctx.globalAlpha = (hot ? 1 : red ? .1 : .25) * 19 / radius;
        halo(x, y, radius, tint, tint + '55', tint + '00');
    }
    ctx.globalAlpha = 1;
    if (hot) halo(x, y, 10, '#fffffa', '#fff4cc', '#ff956000');
    ctx.translate(x - 3, y - 6);
    ctx.rotate(-.33);
    ctx.scale(1, .3);
    disk(0, 0, 6.5, '#fffeebaa');
    ctx.restore();
}

export function paintBreda(
    ctx: CanvasRenderingContext2D, sign: BaySign, panel: BayPanel, view: View, wall: boolean, light: Lighting,
) {
    const { box, vertical, screw, disk } = brushes(ctx);
    const { width, height } = panel;
    const { cells } = bredaFront(sign);
    const day = light === 'daylight';
    ctx.save();
    if (wall) {
        paintCab(ctx, width, view, light);
        box(-11, -2, width + 22, 161, '#131417', 9);
        box(-8, -1, width + 16, 157, '#050607', 8);
        box(-6, 0, width + 12, 154, vertical(0, 154, '#555355', '#222224', '#181819', '#383531'), 6);
        box(-4, 1, width + 8, 150, '#000002', 6);
    }
    // Keep the lens flare inside the physical panel, including on a
    // transparent PNG padded to a custom aspect ratio.
    ctx.beginPath();
    ctx.rect(0, 0, width, height);
    ctx.clip();
    box(0, 0, width, height, day ? '#1e292a' : '#121112');
    box(47, 6, width - 94, 138, '#050708', 4);
    box(48, 7, width - 96, 136, day ? '#202320' : '#1d1917', 4);
    box(49, 8, width - 98, 134, vertical(8, 124, '#000000c7', '#1a17175c', '#00000023', '#2b2b2522'), 3);
    modules(ctx, cells, day);
    backlight(ctx, cells, width, light);
    for (const x of [26, width - 26]) {
        indicator(ctx, x, 36, light);
        indicator(ctx, x, 114, light);
    }
    box(0, 2, width, 22, vertical(2, 22, '#0000009f', '#00000026', '#00000000'));
    for (const x of [3, 45, width - 46, width - 3]) {
        for (const y of [6, 145]) screw(x, y, 1.25);
    }
    reflectGlass(ctx, width, light);
    for (const y of [1, 149]) {
        for (let x = 0; x < width; x += 1.5) disk(x, y, .53, '#000000ab');
    }
    box(1, 1.3, width - 3, .47, '#f7eed952');
    ctx.restore();
}
