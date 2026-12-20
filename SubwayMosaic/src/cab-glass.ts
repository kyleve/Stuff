import type { View } from './bay-art.ts';
import { random } from './geometry.ts';
import type { Lighting } from './lighting.ts';

type Paint = string | CanvasGradient;

export function brushes(ctx: CanvasRenderingContext2D) {
    function box(x: number, y: number, width: number, height: number, color: Paint, radius = 0) {
        ctx.fillStyle = color;
        if (!radius) return ctx.fillRect(x, y, width, height);
        ctx.beginPath();
        ctx.roundRect(x, y, width, height, radius);
        ctx.fill();
    }

    function disk(x: number, y: number, radius: number, color: Paint) {
        ctx.fillStyle = color;
        ctx.beginPath();
        ctx.arc(x, y, radius, 0, 2 * Math.PI);
        ctx.fill();
    }

    function line(x: number, y: number, endX: number, endY: number, color: string, weight: number) {
        ctx.beginPath();
        ctx.moveTo(x, y);
        ctx.lineTo(endX, endY);
        ctx.lineWidth = weight;
        ctx.strokeStyle = color;
        ctx.stroke();
    }

    function gradient(fill: CanvasGradient, colors: string[]) {
        colors.forEach((color, i) => fill.addColorStop(i / (colors.length - 1), color));
        return fill;
    }

    function vertical(y: number, length: number, ...colors: string[]) {
        return gradient(ctx.createLinearGradient(0, y, 0, y + length), colors);
    }

    function horizontal(x: number, length: number, ...colors: string[]) {
        return gradient(ctx.createLinearGradient(x, 0, x + length, 0), colors);
    }

    function halo(x: number, y: number, radius: number, ...colors: string[]) {
        disk(x, y, radius, gradient(ctx.createRadialGradient(x, y, 0, x, y, radius), colors));
    }

    function screw(x: number, y: number, radius: number) {
        disk(x, y + .8, radius + 1, '#0000003d');
        disk(x, y, radius + .45, '#131415');
        disk(x, y, radius, vertical(y - radius, 2 * radius, '#ddd7b7', '#595957', '#202223', '#d8cfc1'));
        disk(x, y, radius * .73, '#3d3d39');
        ctx.save();
        ctx.translate(x, y);
        ctx.rotate(x * .17);
        const end = .65 * radius;
        line(-end, 0, end, 0, '#070707', radius * .33);
        line(0, -end, 0, end, '#070707', radius * .33);
        ctx.restore();
    }

    return { box, disk, line, vertical, horizontal, halo, screw };
}

// Defocus reflections and light spill in sign coordinates. Small, resampled
// layers avoid a second full-resolution buffer and work without Canvas filters.
export function softLayer(
    ctx: CanvasRenderingContext2D, width: number, height: number, pitch: number, opacity: number,
    paint: (layer: CanvasRenderingContext2D) => void, mode: GlobalCompositeOperation = 'source-over',
) {
    const canvas = document.createElement('canvas');
    canvas.width = Math.min(1024, Math.ceil(width / pitch));
    canvas.height = Math.ceil(height / pitch);
    const layer = canvas.getContext('2d')!;
    layer.scale(canvas.width / width, canvas.height / height);
    paint(layer);
    ctx.save();
    ctx.globalCompositeOperation = mode;
    ctx.globalAlpha = opacity;
    ctx.drawImage(canvas, 0, 0, width, height);
    ctx.restore();
    canvas.width = 0;
}

const visor: Record<Lighting, string[]> = {
    station: ['#494649', '#635e5b', '#786f63', '#5a5349', '#373230', '#201f21'],
    daylight: ['#98abbc', '#a4b8cb', '#9aafc0', '#657584', '#475260', '#222733'],
    sunset: ['#957769', '#d09568', '#c58360', '#896451', '#553729', '#362827'],
    night: ['#182732', '#30393d', '#2e353b', '#192423', '#121823', '#100e16'],
    studio: ['#787878', '#989898', '#a9a9a9', '#606060', '#454545', '#222222'],
};

export function paintCab(ctx: CanvasRenderingContext2D, width: number, view: View, light: Lighting) {
    const { box, vertical, horizontal, screw } = brushes(ctx);
    const metal = visor[light];
    const bottom = view.y + view.height;
    const rand = random(175);
    box(view.x, view.y, view.width, view.height, horizontal(-46, width + 92, metal[2], metal[1], metal[4]));
    box(-48, view.y, 28, view.height, horizontal(-48, 28, '#0007', '#fffde866', '#fffde977', '#000b'));
    box(-32, view.y, width + 64, view.height, horizontal(0, width, metal[2], metal[3], metal[4]));
    box(-26, view.y, width + 52, view.height, '#151717');
    box(-23, view.y, width + 46, bottom - view.y, vertical(-54, 59, ...metal));
    box(-23, view.y, width + 46, 5 - view.y, horizontal(0, width, '#fff8cd3a', '#19152227', '#050c1748', '#1a161e18'));
    for (let i = 0; i < width / 3; i++) {
        box(rand() * (width + 66) - 47, rand() * 56 - 55, 40 + rand() * 260, .12, rand() < .55 ? '#ffffff12' : '#00000011');
    }
    const bolts = Math.round(width / 110);
    for (let i = 0; i < bolts; i++) screw(22 + i * (width - 44) / (bolts - 1), -35, 2.1);
    box(-24, -13, width + 48, bottom + 28, '#0000007b', 8);
    box(-21, -11, width + 42, bottom + 28, vertical(-11, 18, '#141416', '#38363a', '#18181b', '#0a0c10'), 7);

    // The edge of the windshield appears below the display at wider margins.
    if (bottom <= 162) return;
    box(-19, 162, width + 38, bottom, '#000', 22);
    box(-17, 164, width + 34, bottom, '#333537', 21);
    box(-16, 165, width + 32, bottom, '#0b0c0e', 21);
    ctx.save();
    ctx.beginPath();
    ctx.roundRect(-10, 171, width + 20, bottom, 17);
    ctx.clip();
    ctx.translate(-10, 171);
    ctx.scale((width + 20) / 668, 1);
    box(0, 0, 668, bottom, horizontal(0, 668, '#403e31', metal[1], metal[2], '#2a271f', metal[3], metal[2], '#332e2c'));
    softLayer(ctx, 668, 400, 4, light === 'daylight' ? .45 : .85, layer => {
        const { box } = brushes(layer);
        for (const x of [0, 35, 90, 176, 194, 315, 405, 512, 588, 612]) {
            box(x, 3, 14 + rand() * 29, 400, '#24241fec');
            box(x + 1, 3, 2, 400, '#ada790');
        }
        layer.fillStyle = '#fffadc99';
        layer.fill(new Path2D('M233 0h109l-30 45h-60Z M491 0h109l-30 45h-60Z M555 0h109l-30 45h-60Z'));
        box(0, 3, 670, 5, '#242428cc');
    });
    ctx.fillStyle = '#0a0f11dc';
    ctx.fill(new Path2D('M110 -4l168 4 -25 65H174Z M274 -3l145 0 -21 46h-84Z'));
    box(0, 0, 668, bottom, vertical(0, 258, '#0a0f135c', '#1a2833be', '#172430'));
    ctx.restore();
}

const glass: Record<Lighting, string[]> = {
    station: ['#1b212236', '#301f1006', '#8f73510e', '#b083530a'],
    daylight: ['#8496ad77', '#779cba8c', '#55728c6f', '#31495430'],
    sunset: ['#ffc28862', '#f49c5844', '#bc593b3c', '#542d3230'],
    night: ['#2e417027', '#16152713', '#2529390e', '#18385727'],
    studio: ['#eeeefa17', '#eeeeee03', '#90909009'],
};

export function reflectGlass(ctx: CanvasRenderingContext2D, width: number, light: Lighting) {
    const { box, vertical } = brushes(ctx);
    box(0, 0, width, 150, vertical(0, 145, ...glass[light]));
    if (light === 'studio') return;
    // The skyline and ceiling strips span the whole window, even when a
    // destination needs more than the standard twelve cells.
    ctx.save();
    ctx.scale(width / 648, 1);
    if (light === 'station') {
        softLayer(ctx, 648, 150, 5, .2, layer => {
            layer.fillStyle = '#9a8651';
            for (let i = 0; i < 10; i++) layer.fill(new Path2D('M' + (i * 94 - 120) + ' -4l53 0 33 90h-26Z'));
        });
        softLayer(ctx, 648, 150, 4, .26, layer => {
            layer.fillStyle = '#fff9db';
            layer.fill(new Path2D('M24 4L117 10 118 15 25 10Z M123 10L218 16 216 19 122 15Z M223 16L299 21 298 24 222 20Z M462 35L590 14 589 20 461 40Z M597 13L662 4 659 10 596 19Z M-4 123L118 130 116 132 -5 126Z M120 130L248 135 249 137 121 133Z'));
        }, 'screen');
    } else {
        softLayer(ctx, 648, 150, 2, light === 'night' ? .14 : .32, layer => {
            layer.fillStyle = '#0c1924';
            layer.fill(new Path2D('M-6 0L68 30L69 44L112 50L112 82L183 70L226 77L231 102L262 102L265 134L352 134L378 119L456 126L461 76L513 75L513 52L623 31L650 9V151H-6Z'));
            layer.fillStyle = light === 'night' ? '#ebb771' : '#81919b';
            for (let x = -36; x < 204; x += 15) {
                layer.fillRect(x, 61 + x * .23, 7.5, 23);
                layer.fillRect(x, 92 + x * .22, 7.5, 21);
            }
            for (const x of [525, 561, 590, 614]) layer.fillRect(x, 62 - (x - 524) * .2, 13, 45);
            layer.strokeStyle = '#142433';
            layer.lineWidth = 1.35;
            layer.stroke(new Path2D('M-3 0Q235 79 647 101 M127 -2Q400 79 659 85 M-6 64Q262 38 529 -10 M345 156L402 -10'));
            layer.lineWidth = 5;
            layer.stroke(new Path2D('M526 -4L553 176 M486 13L594 1'));
        });
    }
    ctx.restore();
}
