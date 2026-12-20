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

export function drawScrews(ctx: CanvasRenderingContext2D, plate: Plate, main: boolean, design: StreetSign) {
    const inset = main ? .32 : .26, radius = inset * .67;
    const sunset = design.lighting === 'sunset', night = design.lighting === 'night';
    const z = design.lighting === 'studio' ? 1.6 : sunset || design.lighting === 'daylight' ? .68 : .8;
    const dx = .105 * (sunset ? -1.6 : .8) / z, dy = .105 * (sunset ? .5 : 1.1) / z;
    function disk(x: number, y: number, r: number, color: CanvasGradient | string) {
        const circle = new Path2D();
        circle.arc(x, y, r, 0, 2 * Math.PI);
        ctx.fillStyle = color;
        ctx.fill(circle);
    }
    for (const side of [-1, 1]) {
        ctx.save();
        const bounds = new Path2D();
        bounds.rect(plate.x, plate.y, plate.width, plate.height);
        ctx.clip(bounds);
        ctx.translate(plate.x + plate.width / 2 + side * (plate.width / 2 - inset), plate.y + plate.height / 2);
        const shadow = ctx.createRadialGradient(dx, dy, radius * .6, dx, dy, radius * 1.35);
        shadow.addColorStop(0, '#0d14268a');
        shadow.addColorStop(1, '#0d142600');
        disk(dx, dy, radius * 1.35, shadow);
        const metal = ctx.createRadialGradient(sunset ? .087 : -.062, sunset ? -.03 : -.087, 0, 0, 0, radius);
        metal.addColorStop(0, night ? '#aab5cb' : sunset ? '#ffd598' : '#fffae9');
        metal.addColorStop(.25, night ? '#565e6f' : '#b3aa99');
        metal.addColorStop(.78, '#403f3a');
        metal.addColorStop(.82, night ? '#6b7077' : '#aba497');
        metal.addColorStop(1, '#35332d');
        disk(0, 0, radius, metal);
        ctx.rotate(-side * 1.07 - .28);
        ctx.fillStyle = '#2c2822';
        ctx.fillRect(-radius * .59, -.016, radius * 1.18, .032);
        ctx.restore();
    }
}
