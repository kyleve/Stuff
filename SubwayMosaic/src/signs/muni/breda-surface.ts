import type { BayPanel, BaySign } from '../bay/bay-art.ts';
import { brushes, reflectGlass, softLayer } from '../bay/cab-glass.ts';
import { random } from '../../rendering/geometry.ts';
import type { Lighting } from '../../rendering/lighting.ts';
import { bredaFront, bredaInterior, type Cell } from './muni-displays.ts';
import { fontFamily } from '../sign-layout.ts';

function modules(ctx: CanvasRenderingContext2D, cells: Cell[], lighting: 'day' | 'shade' | 'inside') {
    const { box, vertical, line } = brushes(ctx);
    const rand = random(927);
    const day = lighting === 'day';
    const colors = lighting === 'inside' ? ['#99535a', '#bf626d', '#cc5b70']
        : day ? ['#233332', '#31423e', '#2b3633'] : ['#392930', '#654543', '#433131'];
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
                const left = x + column * unit;
                const top = y + row * unit;
                box(left + .28, top + .28, unit - .56, unit - .56, rand() > .5 ? '#ffe99809' : '#1210090b');
                // Diagonal shutters remain faintly visible behind the polarizer.
                if (row === 1 || row === 3) {
                    const reverse = (row === 1) === (column === 2);
                    line(left, top + (reverse ? unit : 0), left + unit, top + (reverse ? 0 : unit), '#100d141c', .46);
                }
            }
        }
        for (const edge of [x, x + width - 4]) {
            box(edge, y - 1.4, 3, .45, '#bbb08e6e');
            box(edge, y + height + 1.1, 3, .42, '#b596835a');
        }
    }
}

const bloom: Record<Lighting, number> = { station: .8, daylight: .065, sunset: .38, night: .98, studio: .25 };

export function emissionLayer(ctx: CanvasRenderingContext2D) {
    const layer = document.createElement('canvas');
    layer.width = ctx.canvas.width;
    layer.height = ctx.canvas.height;
    const output = layer.getContext('2d')!;
    // Three.js samples RGB alone for emission. Composite on black so
    // partially covered pixels retain their brightness at the glass edge.
    output.fillStyle = '#000';
    output.fillRect(0, 0, layer.width, layer.height);
    output.setTransform(ctx.getTransform());
    return output;
}

function backlight(ctx: CanvasRenderingContext2D, cells: Cell[], width: number, height: number, light: Lighting) {
    const day = light === 'daylight' && height === 150;
    const rand = random(471);
    const colors = day ? ['#bdaf58', '#f0d477', '#c4b160'] : ['#ffae33', '#ffec9a', '#ffbe43'];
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
                // Keep a slight falloff at both ends of the fluorescent tube.
                const distance = Math.abs((x + unit * 1.5) / width - .5);
                layer.globalAlpha = .93 + rand() * .07 - .45 * distance ** 2;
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
    const spread = height === 108 ? .28 + .46 * bloom[light] : bloom[light];
    softLayer(ctx, width, height, 5, spread * .45, layer => letters(layer, false), 'lighter');
    softLayer(ctx, width, height, 17, spread * .39, layer => letters(layer, false), 'lighter');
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
    ctx: CanvasRenderingContext2D, sign: BaySign, panel: BayPanel, light: Lighting,
) {
    const { box, vertical, screw, disk } = brushes(ctx);
    const { width, height } = panel;
    const model = sign.view === 'model';
    const lamp = model ? emissionLayer(ctx) : ctx;
    if (sign.option === 'Inside') {
        const { cells } = bredaInterior(sign);
        box(0, 0, width, height, vertical(0, height, '#292420', '#0b090c', '#19151a', '#110e0e'));
        box(6, 14, width - 12, 80, '#180f14', 3);
        modules(ctx, cells, 'inside');
        for (const y of [12, 95]) {
            box(3, y, width - 6, 2, vertical(y, 2, '#08070a', '#716655'));
            for (const x of [8, width - 8]) screw(x, y, 2.1);
        }
        backlight(lamp, cells, width, height, light);
        return model ? lamp.canvas : undefined;
    }
    const { cells } = bredaFront(sign);
    const day = light === 'daylight';
    ctx.save();
    // Keep the lens flare inside the physical panel, including on a
    // transparent PNG padded to a custom aspect ratio.
    ctx.beginPath();
    ctx.rect(0, 0, width, height);
    ctx.clip();
    box(0, 0, width, height, day ? '#1e292a' : '#121112');
    box(47, 6, width - 94, 138, '#050708', 4);
    box(48, 7, width - 96, 136, day ? '#202320' : '#1d1917', 4);
    box(49, 8, width - 98, 134, vertical(8, 124, '#000000c7', '#1a17175c', '#00000023', '#2b2b2522'), 3);
    modules(ctx, cells, day ? 'day' : 'shade');
    backlight(lamp, cells, width, height, light);
    for (const x of [26, width - 26]) {
        indicator(lamp, x, 36, light);
        indicator(lamp, x, 114, light);
    }
    box(0, 2, width, 22, vertical(2, 22, '#0000009f', '#00000026', '#00000000'));
    for (const x of [3, 45, width - 46, width - 3]) {
        for (const y of [6, 145]) screw(x, y, 1.25);
    }
    // The model already has a continuous windshield above the lamps.
    if (!model) reflectGlass(ctx, width, light);
    for (const y of [1, 149]) {
        for (let x = 0; x < width; x += 1.5) disk(x, y, .53, '#000000ab');
    }
    box(1, 1.3, width - 3, .47, '#f7eed952');
    ctx.restore();
    return model ? lamp.canvas : undefined;
}
