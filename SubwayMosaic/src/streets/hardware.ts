import type { View } from '../mosaic/layout.ts';
import type { Plate } from './plates.ts';
import type { StreetSign } from './street.ts';

export function drawPost(ctx: CanvasRenderingContext2D, plates: Plate[], view: View, design: StreetSign) {
    const [blade, number] = plates;
    const top = (number ?? blade).y, base = blade.y + blade.height;
    const modern = design.era === 'aluminum' || design.era === 'modern';
    const night = design.lighting === 'night', sunset = design.lighting === 'sunset';
    ctx.save();
    ctx.translate(blade.x + blade.width / 2, 0);
    if (sunset) ctx.scale(-1, 1);
    const metal = ctx.createLinearGradient(-1.65, 0, 1.65, 0);
    const colors = modern
        ? night ? ['#212431', '#686f85', '#535971', '#393e54', '#262835']
            : ['#38393a', sunset ? '#c59460' : '#acaca4', '#898981', '#636361', '#3b4044']
        : night ? ['#10111b', '#272c39', '#1e222d', '#131521', '#0e1018']
            : ['#191d1b', sunset ? '#65503c' : '#454944', '#343834', '#202322', '#151717'];
    colors.forEach((color, i) => metal.addColorStop(i / (colors.length - 1), color));
    ctx.fillStyle = metal;
    ctx.fillRect(-1.35, top, 2.7, view.y + view.height - top);
    // Use the same radius and rise as the turned pieces behind the 3D blades.
    function turning(y: number, profile: [number, number][]) {
        const path = new Path2D();
        for (const [radius, rise] of profile) path.lineTo(radius, y - rise);
        for (const [radius, rise] of profile.toReversed()) path.lineTo(-radius, y - rise);
        path.closePath();
        ctx.save();
        ctx.clip(path);
        ctx.fillStyle = metal;
        ctx.fill(path);
        for (let i = 1; i < profile.length; i++) {
            const [radius, rise] = profile[i], [previous, start] = profile[i - 1];
            if (Math.abs(radius - previous) < .08) continue;
            ctx.fillStyle = radius < previous ? '#fff4d825' : '#05060b65';
            ctx.fillRect(-2, y - start, 4, start - rise);
        }
        ctx.restore();
    }
    turning(base, [[1.34, -1.1], [1.62, -.96], [1.68, -.83], [1.68, -.54], [1.45, -.47], [1.45, .5]]);
    turning(top, modern ? [[1.4, -.2], [1.44, .12], [1.37, .25], [0, .32]] : [
        [1.36, -.3], [1.39, .12], [1.45, .17], [1.45, .3], [.68, .42], [.61, .82],
        [.87, 1.01], [.87, 1.14], [.31, 1.38], [.2, 2.53], [0, 2.62],
    ]);
    ctx.fillStyle = '#08090870';
    ctx.fillRect(-1.45, base, 2.9, .44);
    if (number) {
        ctx.fillStyle = night ? '#1d212c' : modern ? '#595a59' : '#303330';
        for (const side of [-1, 1]) ctx.fillRect(side * 3.3 - .33, blade.y - 1.15, .66, 2.3);
    }
    ctx.restore();
}

const tint = {
    station: '#f6f5f1', daylight: '#f4faff', sunset: '#ffcb92', night: '#7585a4', studio: '#eeedea',
};

export function finishBlades(ctx: CanvasRenderingContext2D, plates: Plate[], design: StreetSign) {
    for (const [i, { x, y, width, height, radius }] of plates.entries()) {
        ctx.save();
        ctx.beginPath();
        ctx.roundRect(x, y, width, height, radius);
        ctx.clip();
        ctx.globalCompositeOperation = 'multiply';
        ctx.fillStyle = tint[design.lighting ?? 'station'];
        ctx.fillRect(x, y, width, height);
        const stain = ctx.createLinearGradient(0, y, 0, y + height);
        stain.addColorStop(0, '#ad845435');
        stain.addColorStop(.25, '#ad845420');
        stain.addColorStop(1, '#6b49287a');
        ctx.globalAlpha = design.wear;
        ctx.fillStyle = stain;
        ctx.fillRect(x, y, width, height);
        ctx.restore();

        const inset = i === 0 ? .32 : .26;
        for (const end of [x + inset, x + width - inset]) {
            ctx.beginPath();
            ctx.arc(end, y + height / 2, inset * .67, 0, 2 * Math.PI);
            ctx.fillStyle = design.lighting === 'night' ? '#505364' : '#8d877a';
            ctx.fill();
        }
    }
}
