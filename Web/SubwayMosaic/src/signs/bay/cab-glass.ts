import type { Lighting } from '../../rendering/lighting.ts';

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
