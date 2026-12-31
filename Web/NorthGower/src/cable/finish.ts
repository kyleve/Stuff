import { DoubleSide, MeshPhysicalMaterial, MeshStandardMaterial } from 'three';
import { label } from '../car/parts.ts';
import { powell } from './dimensions.ts';

type Pen = CanvasRenderingContext2D;
const brown = '#511e23', leaf = '#f9ca6b', parchment = '#fff5da';

function letters(ctx: Pen, text: string, x: number, y: number, width: number, size: number, color: string, font = 'Georgia, serif') {
    ctx.save();
    ctx.font = 'bold ' + size + 'px ' + font;
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    ctx.fillStyle = color;
    ctx.translate(x, y);
    ctx.scale(width / ctx.measureText(text).width, 1);
    ctx.fillText(text, 0, 0);
    ctx.restore();
}

function number(ctx: Pen, x: number, y: number, width: number, size: number) {
    letters(ctx, powell.number, x + 2, y + 2, width, size, '#522617');
    letters(ctx, powell.number, x, y, width, size, '#cd923e');
}

function destination(ctx: Pen, x: number, y: number, size: number) {
    ctx.save();
    ctx.translate(x, y);
    ctx.scale(size / 200, size / 200);
    ctx.fillStyle = brown;
    ctx.fillRect(-100, -118, 200, 236);
    for (const [text, height, width, font] of [
        ['POWELL', -92, 172, 35], ['A N D', -60, 92, 25], ['MARKET', -30, 172, 34],
        ['HYDE & BEACH', 28, 176, 29], ['FISHERMAN’S', 65, 165, 28], ['WHARF', 95, 116, 27],
    ] as const) letters(ctx, text, 0, height, width, font, leaf);
    ctx.fillStyle = leaf;
    ctx.fillRect(-88, -3, 176, 2);
    ctx.restore();
}

// An original period travel placard in the advertising space on the car.
// The golden sun and the towers stay distinct even in the garage thumbnail.
function poster(ctx: Pen, width: number, height: number) {
    ctx.save();
    ctx.scale(width / 500, height / 240);
    const sky = ctx.createLinearGradient(0, 0, 0, 200);
    sky.addColorStop(0, '#23465b');
    sky.addColorStop(0.7, '#64aabc');
    sky.addColorStop(1, '#ffcf8f');
    ctx.fillStyle = sky;
    ctx.fillRect(0, 0, 500, 240);
    ctx.fillStyle = '#ffd56a';
    ctx.beginPath();
    ctx.arc(155, 111, 82, 0, Math.PI * 2);
    ctx.fill();
    ctx.fillStyle = '#1a4052';
    ctx.fillRect(0, 174, 500, 66);
    for (let i = 0; i < 20; i++) {
        ctx.fillStyle = i % 3 ? '#58a1ac' : '#ffdc99';
        ctx.fillRect((i * 103) % 462, 178 + (i * 17) % 53, 8 + i, 2);
    }
    ctx.strokeStyle = ctx.fillStyle = '#bc4023';
    ctx.lineWidth = 4;
    for (const x of [92, 361]) {
        for (const d of [-11, 5]) ctx.fillRect(x + d, 27, 6, 157);
        for (let y = 37; y < 178; y += 17) ctx.fillRect(x - 9, y, 18, 6);
    }
    ctx.beginPath();
    ctx.moveTo(0, 129);
    ctx.quadraticCurveTo(52, 119, 92, 33);
    ctx.quadraticCurveTo(220, 205, 361, 33);
    ctx.quadraticCurveTo(426, 125, 500, 142);
    ctx.stroke();
    for (let i = 1; i < 23; i++) {
        const t = i / 23;
        const cable = 33 + 344 * t * (1 - t);
        ctx.fillRect(92 + 269 * t, cable, 1.7, 143 - cable);
    }
    ctx.fillRect(0, 141, 500, 9);
    ctx.restore();
}

function shield(rear: boolean) {
    return label(1024, 416, ctx => {
        ctx.fillStyle = '#fff8e9';
        ctx.fillRect(0, 0, 1024, 416);
        ctx.strokeStyle = rear ? '#782a35' : '#805230';
        ctx.lineWidth = 6;
        ctx.strokeRect(13, 12, 998, 392);
        if (rear) {
            ctx.fillStyle = '#832639';
            ctx.fillRect(13, 14, 998, 52);
            ctx.fillRect(13, 350, 998, 52);
            letters(ctx, 'M A R K E T    S T R E E T   &', 512, 43, 753, 51, parchment);
            letters(ctx, 'F I S H E R M A N ’ S    W H A R F', 512, 379, 842, 51, parchment);
            destination(ctx, 205, 208, 232);
            number(ctx, 508, 216, 162, 118);
            ctx.fillStyle = '#ffa92b';
            ctx.fillRect(706, 79, 211, 258);
            ctx.fillStyle = '#ac2e28';
            ctx.beginPath();
            ctx.arc(811, 208, 94, 0, Math.PI * 2);
            ctx.fill();
            letters(ctx, 'DO NOT', 811, 167, 133, 36, parchment, 'Arial');
            letters(ctx, 'PASS', 811, 209, 138, 44, parchment, 'Arial');
            letters(ctx, 'CABLE CAR', 811, 252, 139, 26, parchment, 'Arial');
        } else {
            destination(ctx, 202, 208, 236);
            number(ctx, 512, 88, 174, 88);
            ctx.translate(713, 68);
            poster(ctx, 228, 201);
            ctx.fillStyle = brown;
            ctx.fillRect(0, 201, 228, 79);
            letters(ctx, 'SAN FRANCISCO', 114, 243, 200, 39, parchment);
        }
    });
}

function stripe(width: number, text: string, ink: string, paint: string) {
    return label(width, 80, ctx => {
        ctx.fillStyle = paint;
        ctx.fillRect(0, 0, width, 80);
        ctx.strokeStyle = ink;
        ctx.lineWidth = 2;
        ctx.strokeRect(4, 4, width - 8, 72);
        letters(ctx, text, width / 2, 44, width - 72, 60, ink);
    });
}

function varnish() {
    const oak = label(512, 96, ctx => {
        ctx.fillStyle = '#b97638';
        ctx.fillRect(0, 0, 512, 96);
        for (let y = 0; y < 96; y++) {
            ctx.strokeStyle = y % 4 ? '#4b191017' : '#ffcf6b66';
            ctx.lineWidth = 0.7 + Math.sin(15 * y) * 0.44;
            ctx.beginPath();
            ctx.moveTo(0, y);
            ctx.bezierCurveTo(160, y + 5 * Math.cos(y), 370, y + 3 * Math.sin(y), 512, y + 2);
            ctx.stroke();
        }
    });
    oak.metalness = 0;
    oak.roughness = 0.29;
    return oak;
}

export function finishes() {
    const solid = (color: number, roughness: number, metalness = 0, emissive = 0) =>
        new MeshStandardMaterial({ color, roughness, metalness, emissive, side: DoubleSide });
    const glass = new MeshPhysicalMaterial({
        color: 0x384750, roughness: 0.09, metalness: 0.19, transparent: true, depthWrite: false,
        side: DoubleSide, opacity: 0.365, clearcoat: 0.88, clearcoatRoughness: 0.05,
    });
    glass.forceSinglePass = true;
    // The globe lamps illuminate the underside of the canopy and benches.
    // Reuse the grain for the reflected light without five new point lights.
    const oak = varnish(), lamplit = oak.clone();
    lamplit.emissiveMap = oak.map;
    lamplit.emissive.setRGB(0.33, 0.21, 0.1);
    lamplit.emissiveIntensity = 0;
    return {
        wine: solid(0x661c27, 0.32), ivory: solid(0xfff2d9, 0.34), blue: solid(0xa4c0cc, 0.41),
        canvas: solid(0xd0b285, 0.69), oak, lamplit, rail: solid(0xcb8645, 0.35),
        mahogany: solid(0x542e1d, 0.47), boards: solid(0x573c28, 0.72),
        gold: solid(0xffcd68, 0.32, 0.58), silver: solid(0xdad9cc, 0.34, 0.8),
        iron: solid(0x343437, 0.65, 0.42), black: solid(0x14151a, 0.72, 0.13), glass,
        beam: solid(0xceccc3, 0.21, 0.1, 0xffdf99), red: solid(0xcd1f15, 0.28, 0.09, 0xff1704),
        bulb: solid(0xffebc3, 0.25, 0.04, 0xffce86),
        front: shield(false), rear: shield(true),
        line: stripe(1024, 'P O W E L L    &    H Y D E    Sts.', leaf, brown),
        operator: stripe(1536, 'SAN  FRANCISCO  MUNICIPAL  RAILWAY', '#241e1a', parchment),
        sideNumber: label(256, 128, ctx => number(ctx, 128, 69, 201, 108)),
        advert: label(768, 224, ctx => {
            ctx.fillStyle = '#163c4b';
            ctx.fillRect(0, 0, 768, 224);
            poster(ctx, 317, 224);
            letters(ctx, 'FISHERMAN’S', 545, 69, 382, 69, parchment);
            letters(ctx, 'W H A R F', 545, 143, 341, 70, leaf);
            letters(ctx, 'S A N   F R A N C I S C O', 545, 194, 271, 24, parchment);
        }),
    };
}

export type Finishes = ReturnType<typeof finishes>;
