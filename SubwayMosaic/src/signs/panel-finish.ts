import type { BaySign, View } from './bay/bay-art.ts';
import { brushes, reflectGlass, softLayer } from './bay/cab-glass.ts';
import { random } from '../rendering/geometry.ts';
import type { Surface } from '../rendering/illumination.ts';
import type { Lighting } from '../rendering/lighting.ts';
import type { TransitSign } from './signs.ts';

export function surfaceFor(sign: TransitSign | BaySign): Surface {
    if (sign.kind !== 'bay') return 'paint';
    switch (sign.style) {
        case 'breda': return sign.option === 'Inside' ? 'display' : 'breda';
        case 'muni-castro': return 'brushed';
        case 'bart-lightbox': return 'lightbox';
        case 'bart-vehicle':
        case 'bart-arrival':
        case 'breda-color':
        case 'boeing':
        case 'pcc':
        case 'siemens': return 'display';
        default: return 'paint';
    }
}

// Collect only light emitted by the lettering. A reduced buffer produces a
// soft halo without blurring the dots in the original display or its trim.
export function scatter(ctx: CanvasRenderingContext2D, box: View, view: View, strength: number) {
    const { width, height } = box;
    const scale = ctx.canvas.width / view.width;
    softLayer(ctx, width, height, 5, strength, layer => {
        layer.drawImage(ctx.canvas, -view.x * scale, -view.y * scale, width * scale, height * scale, 0, 0, width, height);
        const glow = layer.getImageData(0, 0, layer.canvas.width, layer.canvas.height);
        for (let k = 0; k < glow.data.length; k += 4) {
            glow.data[k + 3] = Math.max(glow.data[k], glow.data[k + 1]) * 2 - 115;
        }
        layer.putImageData(glow, 0, 0);
    }, 'lighter');
}

function glass(ctx: CanvasRenderingContext2D, sign: BaySign, panel: View, view: View, light: Lighting, wall: boolean) {
    const { width, height } = panel;
    const { box, vertical, horizontal, screw } = brushes(ctx);
    if (sign.style !== 'breda' && sign.style !== 'breda-color' && sign.style !== 'siemens') return;
    const glow = sign.style === 'siemens' ? .54 : .33;
    scatter(ctx, panel, view, glow * (light === 'night' ? 1.4 : light === 'daylight' ? .19 : 1));
    if (sign.style === 'siemens' && sign.option !== 'Side') return;
    // The side window already reflects the scene across the whole pane.
    // Adding a second skyline here would obscure the route in daylight.
    if (!wall || sign.option !== 'Side') {
        ctx.save();
        ctx.globalAlpha = .68;
        ctx.scale(1, height / 150);
        reflectGlass(ctx, width, light);
        ctx.restore();
    }
    box(0, 0, width, height, vertical(0, height, '#00000092', '#201c1500', '#0c0e1200', '#18151208', '#00000065'));
    box(0, 0, width, 7, vertical(0, 7, '#111216', '#5b5551', '#131415', '#0000006b'));
    const trim = 6;
    box(0, height - trim, width, trim, vertical(height - trim, trim, '#00000055', '#434240', '#1f1e21', '#070707'));
    for (const x of [0, width - 5]) {
        box(x, 0, 5, height, horizontal(x, 5, '#100e10', '#474444', '#111113'));
        for (const y of [7, height - 7]) screw(x + 2.5, y, 1.45);
    }
}

function polishedSteel(ctx: CanvasRenderingContext2D, panel: View, light: Lighting) {
    const { box, horizontal } = brushes(ctx);
    const { width, height } = panel;
    ctx.save();
    ctx.globalCompositeOperation = 'overlay';
    box(0, 0, width, height, horizontal(0, width, '#0e1017', '#ded6c6', '#454245', '#eeeeeb', '#241710', '#8f8d7c', '#fffced', '#171511'));
    if (light !== 'studio') {
        // Reflections of the stairs and safety stripe bend around the post.
        ctx.scale(width / 48, height / 216);
        ctx.fillStyle = '#130f17ab';
        ctx.fill(new Path2D('M0 94Q29 119 48 36V61Q26 142 0 107Z M0 127Q27 145 48 81V86Q25 150 0 130Z'));
        ctx.fillStyle = '#ffd0707a';
        ctx.fill(new Path2D('M0 180Q14 163 48 174V177Q15 170 0 186Z'));
    }
    ctx.restore();
}

export function finishPanel(
    ctx: CanvasRenderingContext2D, sign: TransitSign | BaySign, surface: Surface, panel: View, view: View, wall: boolean,
) {
    const light = sign.lighting ?? 'station';
    const { width, height, x, y } = panel;
    const { line, disk } = brushes(ctx);
    ctx.save();
    // Don't introduce pixels in the gaps between a pair of rail boards.
    if (!wall) ctx.globalCompositeOperation = 'source-atop';
    ctx.beginPath();
    ctx.rect(x, y, width, height);
    ctx.clip();
    if (surface === 'display' && sign.kind === 'bay') glass(ctx, sign, panel, view, light, wall);
    if (surface === 'brushed' && sign.kind === 'bay' && sign.option !== 'Brushed') polishedSteel(ctx, panel, light);
    if (surface === 'paint' && light !== 'studio') {
        const gleam = ctx.createLinearGradient(x, y, x + width, y + .28 * height);
        const color = light === 'sunset' ? '#ffce85' : light === 'daylight' ? '#d4eaff' : '#fff7db';
        gleam.addColorStop(0, color + '00');
        gleam.addColorStop(.15, color + '0b');
        gleam.addColorStop(.26, color + '1c');
        gleam.addColorStop(.32, color + '08');
        gleam.addColorStop(.48, color + '00');
        ctx.fillStyle = gleam;
        ctx.fillRect(x, y, width, height);
    }
    const rand = random(329);
    const dust = Math.min(4800, Math.round(sign.wear * width * height / 13));
    for (let i = 0; i < dust; i++) {
        const left = x + rand() * width;
        const top = y + height * (i % 3 === 0 ? 1 - rand() ** 4 * .06 : rand());
        if (i % 23 === 0) line(left, top, left + 1 + rand() * 4, top - rand(), '#fff3d439', .43);
        else disk(left, top, .1 + rand() ** 3 * .6, rand() < .54 ? '#fff8db45' : '#21181b5b');
    }
    ctx.restore();
}
