import type { BayPanel, BaySign, View } from '../bay/bay-art.ts';
import { brushes, emissionLayer, reflectGlass, softLayer } from '../bay/cab-glass.ts';
import { random } from '../../rendering/geometry.ts';

function outline(ctx: CanvasRenderingContext2D, shape: Path2D, weight: number, color: CanvasGradient | string) {
    ctx.lineWidth = weight;
    ctx.strokeStyle = color;
    ctx.stroke(shape);
}

// The web curves away over a pair of rollers. The weave and creases stay
// fixed to the lettering even in a crop showing just a sliver of the cab.
function cloth(ctx: CanvasRenderingContext2D, { x, y, width, height }: View, wear: number) {
    const { box, vertical, horizontal } = brushes(ctx);
    const rand = random(117 + Math.round(x));
    ctx.save();
    ctx.translate(x, y);
    ctx.beginPath();
    ctx.rect(0, 0, width, height);
    ctx.clip();
    box(0, 0, width, 17, vertical(0, 17, '#050506ed', '#090a09a3', '#16181455', '#dfd09f14', '#ffeacd00'));
    box(0, height - 15, width, 15, vertical(height - 15, 15, '#f9daa800', '#eed9ac0c', '#372a214d', '#050406c7'));
    for (const side of [0, width]) {
        box(side, 0, side ? -14 : 14, height, horizontal(side, side ? -14 : 14, '#000000d0', '#00000044', '#00000000'));
    }
    ctx.globalAlpha = .39;
    for (let x = 1; x < width; x += 1.14) {
        box(x, 0, .32, height, rand() < .75 ? '#0000001f' : '#fffdd62b');
    }
    for (let y = .4; y < height; y += .97) {
        box(0, y, width, .3, rand() < .55 ? '#00000021' : '#fffcd620');
    }
    ctx.globalAlpha = .155 + .45 * wear;
    for (let i = 0; i < width / 32; i++) {
        const x = rand() * width;
        const w = 2 + rand() * 12;
        ctx.save();
        ctx.translate(x, 0);
        ctx.transform(1, 0, rand() * .17 - .08, 1, 0, 0);
        box(0, 0, w, height, horizontal(0, w, '#0000', '#05061045', '#fff6cf43', '#fff6cf00'));
        ctx.restore();
    }
    ctx.restore();
}

export function rollsignWindows(panel: BayPanel, pcc: boolean): View[] {
    const { width, height, blindSplit = width / 2 } = panel;
    if (!pcc) return [{ x: 9, y: 9, width: width - 18, height: height - 18 }];
    // The destination or route can widen its own roller independently.
    // Leave five units of the center bar on either side of the split.
    return [
        { x: 16, y: 16, width: blindSplit - 21, height: height - 32 },
        { x: blindSplit + 5, y: 16, width: width - blindSplit - 21, height: height - 32 },
    ];
}

// The letters are translucent, so the same threads and folds interrupt
// both direct and reflected light. Copy the fabric before adding glass.
function transmission(ctx: CanvasRenderingContext2D, windows: View[], openings: Path2D, width: number, height: number) {
    const lamp = emissionLayer(ctx);
    const { canvas } = lamp;
    lamp.clip(openings);
    lamp.drawImage(ctx.canvas, 0, 0, width, height);
    // The dark coat scatters ambient light but transmits very little.
    lamp.save();
    lamp.globalCompositeOperation = 'multiply';
    lamp.globalAlpha = .74;
    lamp.drawImage(ctx.canvas, 0, 0, width, height);
    lamp.restore();

    // Model each blind separately. The light falls off behind the
    // rollers and between the lamps in the middle of a long blind.
    softLayer(lamp, width, height, 3, 1, layer => {
        const { box, halo } = brushes(layer);
        for (const pane of windows) {
            const count = Math.ceil(pane.width / (pane.height * 1.7));
            const step = pane.width / count;
            layer.save();
            layer.beginPath();
            layer.rect(pane.x, pane.y, pane.width, pane.height);
            layer.clip();
            box(pane.x, pane.y, pane.width, pane.height, '#a8a8a8');
            for (let i = 0; i < count; i++) {
                const x = pane.x + step * (i + .5);
                halo(x, pane.y + pane.height * .47, step * .86, '#fff', '#ffffff9c', '#ffffff00');
            }
            layer.restore();
        }
    }, 'multiply');
    // A little of the transmitted light diffuses into the dark print.
    const diffuse = (layer: CanvasRenderingContext2D) => layer.drawImage(canvas, 0, 0, width, height);
    softLayer(lamp, width, height, 4, .27, diffuse, 'screen');
    softLayer(lamp, width, height, 12, .28, diffuse, 'screen');
    return canvas;
}

export function paintRollsign(ctx: CanvasRenderingContext2D, sign: BaySign, panel: BayPanel) {
    const { width, height } = panel;
    const pcc = sign.style === 'pcc';
    const { box, horizontal, vertical, screw } = brushes(ctx);
    const shell = new Path2D();
    shell.roundRect(0, 0, width, height, pcc ? 40 : 7);
    const openings = new Path2D();
    const windows = rollsignWindows(panel, pcc);
    for (const { x, y, width, height } of windows) openings.roundRect(x, y, width, height, pcc ? 24 : 4);

    // The source artwork fills the rectangle. Clear the corners outside
    // the curved housing before painting its rim around the blind openings.
    ctx.save();
    const outside = new Path2D(shell);
    outside.rect(0, 0, width, height);
    ctx.clip(outside, 'evenodd');
    ctx.clearRect(0, 0, width, height);
    ctx.restore();

    ctx.save();
    ctx.clip(shell);
    ctx.save();
    const surround = new Path2D(shell);
    surround.addPath(openings);
    ctx.clip(surround, 'evenodd');
    box(0, 0, width, height, vertical(0, height, '#272724', '#161613', '#191819', '#0a0a09'));
    const trim = new Path2D();
    const gap = pcc ? 7 : 4;
    trim.roundRect(gap, gap, width - gap * 2, height - gap * 2, pcc ? 33 : 5);
    outline(ctx, trim, gap * 2, vertical(0, height, '#72726c', '#373832', '#121412', '#08090a'));
    outline(ctx, trim, gap * 1.6, '#0a0c0d');
    outline(ctx, trim, gap, pcc
        ? horizontal(0, width, '#746e62', '#fff2cf', '#6f6d66', '#cec8b0', '#777369', '#ded7ba', '#4b4b46')
        : vertical(0, height, '#645f57', '#393a39', '#575452'));
    outline(ctx, trim, gap * .6, vertical(gap, height - 2 * gap, '#0a091065', '#1b1c22aa', '#0c0b0d76'));
    outline(ctx, openings, 7, vertical(16, 98, '#161412', '#3b3a36', '#8a887a'));
    outline(ctx, openings, 4, '#070709');
    if (pcc) {
        const bar = windows[1].x - 7;
        box(bar, 12, 4, 106, horizontal(bar, 4, '#55534d', '#1a1917', '#121010', '#44413e'));
    }
    const screws = Math.round(width / 132);
    for (let i = 0; i <= screws; i++) {
        for (const y of [gap, height - gap]) screw(42 + i * (width - 84) / screws, y, pcc ? 1.7 : 1.25);
    }
    ctx.restore();
    ctx.clip(openings);
    for (const pane of windows) cloth(ctx, pane, sign.wear);
    const emission = transmission(ctx, windows, openings, width, height);
    ctx.scale(1, height / 150);
    ctx.globalAlpha = .66;
    reflectGlass(ctx, width, sign.lighting ?? 'station');
    ctx.restore();
    return emission;
}
