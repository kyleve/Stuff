import type { View } from '../mosaic/layout.ts';
import { random } from '../rendering/geometry.ts';
import { village } from './new-york/block.ts';
import type { Projection } from './projection.ts';
import type { StreetSign } from './street.ts';
import type { Lighting } from '../rendering/lighting.ts';

const skies = {
    station: ['#7c9eb6', '#a4c4d9', '#f8f4e9', '#8dabb2', '#72878a'],
    daylight: ['#20609d', '#69ade1', '#eff6f8', '#7198aa', '#658187'],
    sunset: ['#4e5e83', '#ea9981', '#ffe1a4', '#ab7770', '#785761'],
    night: ['#090e20', '#172946', '#605569', '#31384d', '#1c2238'],
    studio: ['#a09991', '#cbc8c1', '#efece6', '', ''],
};

export function streetSky(ctx: CanvasRenderingContext2D, view: View, { city, lighting = 'station' }: StreetSign, corner?: Projection): void {
    const [zenith, sky, haze] = skies[lighting];
    // Keep the aperture in sign inches. A few spare pixels around the frame
    // let the lens sample beyond every edge without fading to transparent.
    const scale = Math.min(8, 768 / Math.max(view.width, view.height));
    const scene = document.createElement('canvas');
    scene.width = Math.round(view.width * scale) + 8;
    scene.height = Math.round(view.height * scale) + 8;
    const { width: w, height: h } = scene;
    const c = scene.getContext('2d')!;
    c.setTransform(scale, 0, 0, scale, w / 2, h / 2);
    const gradient = c.createLinearGradient(0, -Math.max(view.height / 2, 20), 0, 4);
    gradient.addColorStop(0, zenith);
    gradient.addColorStop(.56, sky);
    gradient.addColorStop(1, haze);
    c.fillStyle = gradient;
    c.fillRect(-view.width, -view.height, 2 * view.width, 2 * view.height);
    if (lighting === 'studio') {
        ctx.drawImage(scene, 0, 0, ctx.canvas.width, ctx.canvas.height);
        return;
    }

    if (city === 'nyc') village(c, lighting, view);
    else {
        if (corner) {
            // Raise the eye toward the finial. Keep the roadway below the
            // distant houses, even when exporting a wide phone crop.
            c.translate(-view.x - view.width / 2, corner.distance * Math.tan(corner.pitch) - 7 - view.y - view.height / 2);
        }
        // The nearest houses continue to about 100 inches on either
        // side, the utility wires to 68. Keep their ends out of even
        // the widest custom crop, including the blur beyond its edges.
        const span = Math.max(1, view.width / 126);
        c.scale(span, span);
        sanFrancisco(c, lighting, view);
        if (corner) wires(c, lighting);
    }
    blur(ctx, scene);
}

function sanFrancisco(c: CanvasRenderingContext2D, lighting: Lighting, view: View) {
    const roll = random(1946);
    const night = lighting === 'night';
    const warm = lighting === 'sunset';
    const [, , haze, far, near] = skies[lighting];

    function disc(x: number, y: number, radius: number, color: string) {
        c.fillStyle = color;
        c.beginPath();
        c.arc(x, y, radius, 0, Math.PI * 2);
        c.fill();
    }
    function glow(x: number, y: number, radius: number, color: string) {
        const light = c.createRadialGradient(x, y, 0, x, y, radius);
        light.addColorStop(0, color);
        light.addColorStop(1, color.slice(0, 7) + '00');
        c.fillStyle = light;
        c.fillRect(x - radius, y - radius, radius * 2, radius * 2);
    }
    c.save();
    c.scale(4, 1);
    for (let i = 0; i < 120; i++) glow(roll() * 20 - 10, -roll() * 21, 1 + roll() * 4, haze + '24');
    c.restore();
    for (const ridge of [far, near]) {
        for (let x = -42; x < 42; x += .16) {
            const y = ridge === far ? -1.3 - 2.3 * Math.sin(.2 * x) : .5 + 1.6 * Math.cos(.34 * x);
            c.fillStyle = ridge;
            c.fillRect(x, y - roll() * .5, .3, 11);
            if (roll() < .45) disc(x, y + roll() * 3, roll() * .2, night ? '#ffc477' : '#efe5d7');
        }
    }
    const street = c.createLinearGradient(0, 7, 0, 24);
    street.addColorStop(0, night ? '#262338' : '#929394');
    street.addColorStop(1, night ? '#0b0f1a' : '#46474e');
    c.fillStyle = street;
    c.fillRect(-view.width, 6, 2 * view.width, view.height);

    // Project the trim and window bays toward a shared vanishing point.
    const detail = random(913);
    for (const side of [-1, 1]) {
        c.beginPath();
        c.moveTo(0, 7);
        c.lineTo(100 * side, 93);
        c.lineTo(100 * side, 102);
        c.fillStyle = night ? '#a5896466' : '#e4d6bb73';
        c.fill();
        for (let d = 1.5; d < 90; d *= 1.48) {
            const paint = ['#9aafb1', '#d0a891', '#ede0c7', '#cfc6ac', '#96a295'][Math.floor(roll() * 5)];
            const roof = -.4 - roll() * .26;
            c.save();
            c.translate(0, 7);
            c.scale(side * d, d);
            const panel = (x: number, y: number, width: number, height: number, color: string) => {
                const end = x + width;
                c.fillStyle = color;
                c.beginPath();
                c.moveTo(x, x * y);
                c.lineTo(end, end * y);
                c.lineTo(end, end * (y + height));
                c.lineTo(x, x * (y + height));
                c.fill();
            };
            panel(1, roof, .49, .26 - roof, night ? '#222635' : paint);
            panel(1, roof, .49, .04, '#231f2799');
            panel(1, roof, .49, .015, night ? '#41394a' : '#fbefda');
            for (let y = roof + .07; y < .13; y += .22) {
                for (const x of [1.035, 1.15, 1.235, 1.32]) {
                    panel(x, y, .083, .155, night ? '#171825' : '#f1eddc');
                    const lit = roll() < .33;
                    const glass = night ? lit ? '#ffc578' : '#0b0e1b' : lit ? '#8ca0ac' : '#29343b';
                    panel(x + .012, y + .01, .06, .13, glass);
                    panel(x + .012, y + .01, .06, .03 + .08 * detail(), '#e6e9dc44');
                    panel(x, y + .16, .085, .018, '#291c2188');
                }
            }
            panel(1, roof, .49, .26 - roof, side < 0 ? '#27243255' : '#67391e11');
            c.restore();
        }
    }
    for (const [x, y, radius] of [[10, .8, 2.6], [-13, 0, 3.25], [21, -2, 6], [-24, -3, 5], [25, 1, 4.5]]) {
        c.fillStyle = '#332a26';
        c.fillRect(x - radius * .045, y, radius * .09, 7 + Math.abs(x) * .27 - y);
        for (let j = 0; j < 55; j++) {
            const angle = roll() * Math.PI * 2;
            const length = radius * Math.sqrt(roll());
            const u = Math.cos(angle) * length * .83, v = Math.sin(angle) * length;
            const color = ['#162f30', '#344c37', '#636d39', '#b3ae5a'][Math.floor(roll() * 2 + 1 - v / radius)];
            for (let i = 0; i < 13; i++) {
                const dx = u + radius * (roll() - .5) * .35;
                const dy = v + radius * (roll() - .5) * .44;
                const glint = detail() < .1 ? '#fffcceab' : color;
                disc(x + dx, y + dy, radius * (.022 + roll() * .095), night ? '#0a1320' : glint);
            }
        }
    }
    c.strokeStyle = '#17181d';
    for (const [height, slope] of [[-2.5, .21], [-3.8, .23], [1.6, -.44], [1.82, -.37]]) {
        c.beginPath();
        c.moveTo(-100, height - 100 * slope - 8);
        c.quadraticCurveTo(0, height + 8, 100, height + 100 * slope - 8);
        c.lineWidth = .105;
        c.stroke();
    }
    for (const [x, y] of [[-17.8, -3.4], [13.8, -2.3]]) {
        c.fillStyle = '#20262d';
        c.fillRect(x - .12, y, .24, 7 + Math.abs(x) * .26 - y);
        c.fillRect(x - .44, y - .25, .88, .34);
        disc(x, y - .62, .44, night ? '#ffe29b' : '#f7edd5');
        if (night) glow(x, y - .62, 1.75, '#ffb951cd');
    }
    if (night) {
        for (let i = 0; i < 33; i++) {
            const x = (roll() - .5) * 42, y = 6 + (roll() - .4) * Math.abs(x) * .24;
            const color = ['#ffd286', '#ff4424', '#ffedd3'][i % 3];
            glow(x, y, 1.3, color + '66');
            disc(x, y, .15 + roll() * .27, color);
        }
    } else {
        glow(-11, -3, 16, warm ? '#ffd581ba' : '#fff6dc70');
        glow(6, 2, 24, warm ? '#ec904b55' : lighting === 'station' ? '#d7e3e979' : '#bce2ff35');
        glow(-11.5, -3.5, 5, warm ? '#ffedb9fb' : '#fff8da7a');
    }
}

// A timber crossarm and its ceramic insulators sit well behind the sign.
// The lines sag between poles, just visible through the defocused sky.
function wires(c: CanvasRenderingContext2D, lighting: Lighting) {
    c.save();
    c.translate(9.4, -21.2);
    c.rotate(-.027);
    c.fillStyle = lighting === 'night' ? '#141a2a' : '#544639';
    c.fillRect(-.49, -.36, .98, 31);
    c.fillRect(-.67, 2.6, 1.37, 1.7);
    for (const [y, length] of [[.1, 8.7], [4.26, 10.75]]) {
        c.fillRect(-length / 2, y, length, .47);
        for (const side of [-1, 1]) {
            c.strokeStyle = '#443c35';
            c.lineWidth = .22;
            c.beginPath();
            c.moveTo(0, y + 2.7);
            c.lineTo(2.99 * side, y + .2);
            c.stroke();
            for (const factor of [.47, .28]) {
                const x = length * factor * side;
                c.fillRect(x - .135, y - .68, .27, .9);
                c.fillRect(x - .3, y - .52, .6, .29);
                const slope = .26 + .3 * side * factor;
                c.lineWidth = .089;
                c.strokeStyle = '#252731';
                c.beginPath();
                c.moveTo(x - 78, y - .45 - 78 * slope);
                c.quadraticCurveTo(x - 39, y + 1.53 - 39 * slope, x, y - .45);
                c.lineTo(x + 70, y - 12);
                c.stroke();
            }
        }
    }
    c.restore();
}

function blur(ctx: CanvasRenderingContext2D, scene: HTMLCanvasElement) {
    const { width: w, height: h } = scene;
    // A circular aperture also works on WebKit versions without canvas filters.
    const lens = document.createElement('canvas');
    lens.width = w - 8;
    lens.height = h - 8;
    const soft = lens.getContext('2d')!;
    let samples = 0;
    for (let x = -3; x <= 3; x++) for (let y = -3; y <= 3; y++) {
        if (x * x + y * y > 10) continue;
        soft.globalAlpha = 1 / ++samples;
        soft.drawImage(scene, x - 4, y - 4);
    }
    ctx.drawImage(lens, 0, 0, ctx.canvas.width, ctx.canvas.height);
}
