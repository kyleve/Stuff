import { Color } from 'three';
import type { Elevation } from './elevation.ts';
import { buildingFrame } from './geometry.ts';
import { randomAt } from './random.ts';
import { offset } from './roads.ts';
import { storageSign, trailers } from './storageSite.ts';
import { canvas, canvasMap } from './textures.ts';
import { tiles, type Batch } from './tiles.ts';

const rubber = new Color(0x242324), iron = new Color(0x464142), alloy = new Color(0xa6a49c);
const reflector = new Color(0xb52d22), smoke = new Color(0x2c383f);
const enamel = [0xeeeae1, 0xe6d9c6, 0xdcdedc, 0xf6f5ec, 0xb6b4ab].map(value => new Color(value));

function siding(accent: string, long: boolean) {
    const ctx = canvas(1024, 320);
    ctx.fillStyle = '#fcfaf6';
    ctx.fillRect(0, 0, 1024, 320);
    for (let i = 0; i < 320; i += 11) {
        ctx.fillStyle = 'rgba(76,62,58,0.135)';
        ctx.fillRect(0, i, 1024, 1);
        ctx.fillStyle = '#fff';
        ctx.fillRect(0, i + 1, 1024, 2);
    }
    ctx.fillStyle = '#625f5a';
    ctx.fillRect(0, 279, 1024, 41);
    for (const [dy, fill] of [[0, '#373637'], [39, accent], [55, '#938d80']] as const) {
        ctx.fillStyle = fill;
        ctx.beginPath();
        ctx.moveTo(0, 232 + dy);
        ctx.bezierCurveTo(295, 189 + dy, 574, 231 + dy, 1024, 43 + dy);
        ctx.bezierCurveTo(645, 235 + dy, 493, 231 + dy, 0, 239 + dy);
        ctx.fill();
    }
    function panel(x: number, y: number, width: number, height: number, fill: string) {
        ctx.beginPath();
        ctx.roundRect(x, y, width, height, 12);
        ctx.fillStyle = fill;
        ctx.fill();
        ctx.lineWidth = 5;
        ctx.strokeStyle = '#303030';
        ctx.stroke();
        ctx.lineWidth = 1.5;
        ctx.strokeStyle = '#adacaa';
        ctx.stroke();
    }
    const glass = ctx.createLinearGradient(0, 57, 0, 138);
    glass.addColorStop(0, '#536675');
    glass.addColorStop(0.54, '#2b3842');
    glass.addColorStop(1, '#151a1a');
    function windowAt(x: number, w: number) {
        panel(x, 61, w, 97, '#333b3d');
        ctx.fillStyle = glass;
        ctx.fillRect(x + 6, 67, w - 12, 85);
        ctx.fillStyle = '#141312';
        ctx.fillRect(x + w * 0.47, 63, 6, 92);
        ctx.fillRect(x + 3, 121, w - 6, 4);
    }
    windowAt(79, long ? 192 : 295);
    if (long) windowAt(339, 101);
    windowAt(752, 176);
    panel(523, 35, long ? 101 : 133, 273, '#eae8e4');
    panel(540, 66, long ? 66 : 98, 72, '#38414a');
    ctx.fillStyle = '#1c1d21';
    ctx.fillRect(532, 211, 14, 22);
    ctx.fillStyle = '#b0aba7';
    ctx.fillRect(89, 241, 147, 62);
    for (let y = 245; y < 299; y += 8) {
        ctx.fillStyle = '#594f4a';
        ctx.fillRect(99, y, 128, 3);
    }
    ctx.fillStyle = '#232327';
    ctx.fillRect(79, 7, 713, 13);
    ctx.fillStyle = '#aaa396';
    ctx.fillRect(85, 10, 701, 4);
    return canvasMap(ctx);
}

function nose(accent: string, windowed: boolean) {
    const ctx = canvas(512, 352);
    ctx.fillStyle = '#fff';
    ctx.fillRect(0, 0, 512, 352);
    ctx.fillStyle = '#d8d4cf';
    for (let y = 0; y < 250; y += 16) ctx.fillRect(0, y, 512, 1);
    if (windowed) {
        ctx.fillStyle = '#25292e';
        ctx.beginPath();
        ctx.roundRect(93, 18, 326, 134, 14);
        ctx.fill();
        const glass = ctx.createLinearGradient(0, 0, 0, 159);
        glass.addColorStop(0, '#678091');
        glass.addColorStop(1, '#131a22');
        ctx.fillStyle = glass;
        ctx.fillRect(102, 28, 308, 114);
        ctx.fillStyle = '#1e2223';
        ctx.fillRect(253, 24, 6, 121);
        ctx.fillRect(98, 109, 317, 6);
        ctx.fillStyle = accent;
        ctx.fillRect(0, 178, 512, 19);
        ctx.fillStyle = '#514c49';
        ctx.fillRect(0, 201, 512, 6);
    } else {
        ctx.fillStyle = accent;
        ctx.beginPath();
        ctx.moveTo(0, 201);
        ctx.lineTo(0, 141);
        ctx.quadraticCurveTo(228, 198, 462, 21);
        ctx.quadraticCurveTo(278, 194, 0, 201);
        ctx.fill();
        ctx.fillStyle = '#48413b';
        ctx.beginPath();
        ctx.moveTo(512, 46);
        ctx.quadraticCurveTo(380, 159, 143, 208);
        ctx.quadraticCurveTo(428, 193, 512, 154);
        ctx.fill();
    }
    ctx.fillStyle = '#605d59';
    ctx.fillRect(0, 265, 512, 87);
    ctx.fillStyle = '#95948c';
    for (let y = 268; y < 352; y += 7) {
        for (let x = y % 2 * 4; x < 512; x += 9) ctx.fillRect(x, y, 4, 2);
    }
    return canvasMap(ctx);
}

type Trailer = typeof trailers[number];

// Ground each wheel on the sloped lanes. A level body pivots about the
// axles and the jack under the drawbar extends down to the gravel.
function camper(site: Trailer, batch: Batch, ground: Elevation, trim: ReturnType<typeof finishes>) {
    const { height: top, width, depth } = site;
    const side = width / 2, end = depth / 2;
    const axle = -0.08 * depth;
    const at = (x: number, z: number) => ground(offset(site, -site.yaw, x, -z));
    const base = (at(side, axle) + at(-side, axle)) * 0.5;
    const solid = batch.surface(), { v, box } = buildingFrame(site, base, solid);
    const random = randomAt(site);
    const paint = enamel[Math.floor(random() * enamel.length)];
    const panels = trim[random() < 0.5 ? 0 : 1];
    const walls = batch.surface(depth > 7.4 ? panels.long : panels.short);
    const front = end - 0.42, sill = 0.52;
    const shell = [[-end, sill], [-end, top - 0.14], [-end + 0.17, top],
        [front, top], [end - 0.14, top - 0.23], [end, top - 0.73]];
    for (let i = 1; i < shell.length; i++) {
        const [a, y] = shell[i - 1], [b, upper] = shell[i];
        solid.quad(v(-side, y, a), v(side, y, a), v(side, upper, b), v(-side, upper, b), paint);
    }
    batch.surface(random() < 0.54 ? panels.nose : panels.windowed).quad(v(-side, sill, end), v(side, sill, end),
        v(side, top - 0.73, end), v(-side, top - 0.73, end), paint, 1, 1, 0.69);
    solid.quad(v(-side, sill, end), v(side, sill, end), v(side, sill, -end), v(-side, sill, -end), iron);
    box(0, 0.29, 0, width - 0.5, 0.26, depth - 0.56, rubber);
    box(0, top - 0.02, 0.22, 0.74, 0.22, 0.98, paint);
    box(0, top + 0.04, 0.62, 0.76, 0.09, 0.15, alloy);
    box(0, top, -end * 0.57, 0.46, 0.12, 0.46, alloy);
    box(0, top - 1.16, -end, width * 0.62, 0.75, 0.045, rubber);
    box(0, top - 1.1, -end - 0.02, width * 0.56, 0.63, 0.026, smoke);
    box(0, 0.47, -end, width + 0.04, 0.14, 0.19, iron);
    box(0, 0.42, end + 0.22, 0.64, 0.48, 0.4, rubber);
    box(0, 0.84, end + 0.22, 0.67, 0.07, 0.44, iron);
    const jack = at(0, end + 0.44) - base;
    box(0, jack - 0.04, end + 0.44, 0.083, Math.max(0.12, 0.58 - jack), 0.083, alloy);
    for (const s of [-1, 1]) {
        const x = side * s;
        walls.quad(v(x, sill, -end), v(x, sill, front), v(x, top - 0.14, front),
            v(x, top - 0.14, -end), paint, 1, 1, 0.76);
        solid.quad(v(x, top - 0.14, -end), v(x, top - 0.14, front), v(x, top, front), v(x, top, -end + 0.17), paint);
        solid.quad(v(x, sill, front), v(x, sill, end), v(x, top - 0.73, end), v(x, top - 0.23, end - 0.14), paint);
        solid.quad(v(x, sill, front), v(x, top - 0.23, end - 0.14), v(x, top, front), v(x, top, front), paint);
        box(x * 0.94, top - 0.85, end, 0.1, 0.064, 0.04, new Color(0xe88e31));
        solid.beam(v(s * 0.73, 0.42, end - 0.42), v(0, 0.42, end + 0.79), 0.067, 0.067, iron, 4);
        box(s * (side - 0.19), 0.73, -end - 0.03, 0.16, 0.22, 0.074, reflector);
        for (const z of depth > 6.3 ? [axle - 0.37, axle + 0.37] : [axle]) {
            const y = at(x, z) - base + 0.31;
            solid.beam(v(x - s * 0.23, y, z), v(x, y, z), 0.33, 0.33, rubber, 10);
            solid.beam(v(x, y, z), v(x + s * 0.009, y, z), 0.33, 0, rubber, 10);
            solid.beam(v(x + s * 0.01, y, z), v(x + s * 0.036, y, z), 0.17, 0, alloy, 8);
        }
    }
}

function board() {
    const ctx = canvas(512, 324);
    ctx.fillStyle = '#402d24';
    ctx.fillRect(0, 0, 512, 324);
    ctx.lineWidth = 6;
    ctx.strokeStyle = '#d1b079';
    ctx.strokeRect(11, 11, 490, 302);
    ctx.textAlign = 'center';
    ctx.fillStyle = '#fff4d9';
    ctx.font = 'bold 67px Georgia, serif';
    ctx.fillText('ECHO FARM', 256, 91, 451);
    ctx.font = 'bold 85px Georgia, serif';
    ctx.fillText('STORAGE', 256, 187, 452);
    ctx.fillStyle = '#e7c68c';
    ctx.font = 'bold 33px Helvetica, sans-serif';
    ctx.fillText('INDOOR  •  OUTDOOR', 256, 249);
    ctx.font = '24px Georgia, serif';
    ctx.fillText('Since 1972', 256, 290);
    return canvasMap(ctx);
}

function finishes() {
    return ['#844432', '#476581'].map(accent => ({
        short: siding(accent, false), long: siding(accent, true),
        nose: nose(accent, false), windowed: nose(accent, true),
    }));
}

export function campers(ground: Elevation) {
    const panels = finishes();
    const sign = board();
    return tiles([...trailers, storageSign], 215, (site, batch) => {
        if (site !== storageSign) return camper(site, batch, ground, panels);
        const { v, box } = buildingFrame(site, ground(site), batch.surface());
        const half = site.width / 2;
        for (const side of [-1, 1]) {
            const x = side * half, z = side * 0.089;
            box(x * 0.82, -0.48, 0, 0.18, site.height + 0.36, 0.16, iron);
            batch.surface(sign).quad(v(-x, 0.99, z), v(x, 0.99, z),
                v(x, site.height, z), v(-x, site.height, z), enamel[0]);
        }
        box(0, 0.98, 0, site.width + 0.045, site.height - 0.94, 0.17, iron);
    });
}
