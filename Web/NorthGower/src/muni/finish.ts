import { DoubleSide, MeshPhysicalMaterial, MeshStandardMaterial } from 'three';
import { label } from '../car/parts.ts';
import type { Carbody } from './dimensions.ts';

function lettering(text: string, ink: string, backing?: string) {
    return label(384, 104, ctx => {
        if (backing) {
            ctx.fillStyle = backing;
            ctx.fillRect(0, 0, 384, 104);
        }
        ctx.textAlign = 'center';
        ctx.fillStyle = ink;
        ctx.font = 'bold 100px Arial, sans-serif';
        ctx.fillText(text, 192, 88, 374);
    });
}

// Three nested arches, joined at the baseline. Keep the painted
// channels open even when the logo shrinks to the size of a headlamp.
function worm(ink: string) {
    return label(480, 240, ctx => {
        ctx.fillStyle = ink;
        const arch = (x: number, top: boolean, a: number, b: number) => {
            const y = top ? 64 : 176;
            ctx.beginPath();
            ctx.arc(x, y, a, Math.PI, 0, !top);
            ctx.arc(x, y, b, 0, Math.PI, top);
            ctx.closePath();
            ctx.fill();
        };
        for (const x of [65, 169, 325]) arch(x, true, 48, 29);
        for (const x of [117, 247, 377]) arch(x, false, 48, 29);
        for (const x of [65, 169, 325]) arch(x, true, 22, 3);
        for (const x of [117, 247, 377]) arch(x, false, 22, 3);
        for (let i = 0; i < 16; i++) {
            const x = 17 + i * 26;
            const y = [8, 9, 14, 15].includes(i) ? 18 : 64;
            const bottom = [0, 1, 6, 7, 10, 11].includes(i) ? 222 : 176;
            ctx.fillRect(x, y, 19, bottom - y);
        }
        ctx.fillRect(433, 18, 34, 204);
    });
}

function sign(c: Carbody) {
    const printed = c.id === 'boeing';
    const board = label(1024, 192, ctx => {
        ctx.fillStyle = printed ? '#161c22' : '#0a0e13';
        ctx.fillRect(0, 0, 1024, 192);
        ctx.fillStyle = printed ? '#fffdf0' : c.id === 'breda' ? '#ffc458' : '#ff9b20';
        ctx.textAlign = 'center';
        ctx.font = 'bold 185px Arial, sans-serif';
        ctx.fillText(c.line, 105, 162, 151);
        if (c.id === 'breda') {
            ctx.font = 'bold 87px Arial, sans-serif';
            ctx.fillText(c.route.toUpperCase(), 593, 80);
            ctx.fillText(c.destination.toUpperCase(), 593, 175, 785);
        } else {
            ctx.font = 'bold 114px Arial, sans-serif';
            ctx.fillText(c.route.toUpperCase(), 363, 135, 311);
            ctx.fillText(c.destination.toUpperCase(), 788, 135, 409);
        }
        if (!printed) {
            ctx.fillStyle = '#0b0e1480';
            for (let x = 0; x < 1024; x += 10) ctx.fillRect(x, 0, 2, 192);
            for (let y = 0; y < 192; y += 10) ctx.fillRect(0, y, 1024, 2);
        }
    });
    board.emissiveMap = board.map;
    board.metalness = 0;
    board.roughness = 0.78;
    board.emissive.setScalar(printed ? 0.7 : 2.3);
    return board;
}

function instruments(c: Carbody) {
    const screen = label(768, 208, ctx => {
        ctx.fillStyle = '#242931';
        ctx.fillRect(0, 0, 768, 208);
        const blue = c.id === 'siemens';
        for (const x of [107, 309]) {
            ctx.fillStyle = '#0c1015';
            ctx.beginPath();
            ctx.arc(x, 104, 93, 0, 2 * Math.PI);
            ctx.fill();
            ctx.fillStyle = blue ? '#bce2ff' : '#fff7cc';
            ctx.font = 'bold 17px Arial, sans-serif';
            for (let i = 0; i <= 8; i++) {
                const a = -2.19 + i * 0.55;
                ctx.fillText(String(i * 10), x - 8 + 66 * Math.sin(a), 110 - 66 * Math.cos(a));
            }
            ctx.strokeStyle = '#fe663d';
            ctx.lineWidth = 4;
            ctx.beginPath();
            ctx.moveTo(x, 104);
            ctx.lineTo(x === 107 ? 53 : 320, x === 107 ? 136 : 43);
            ctx.stroke();
        }
        ctx.fillStyle = blue ? '#154464' : '#151c1c';
        ctx.fillRect(427, 14, 324, 180);
        ctx.fillStyle = blue ? '#c6f7ff' : '#ffe9a2';
        ctx.font = 'bold 37px Arial, sans-serif';
        ctx.fillText('MUNI    ' + c.number, 445, 69);
        ctx.fillText(c.line + '  ' + c.destination.toUpperCase(), 445, 134, 282);
        ctx.fillStyle = '#4cc482';
        ctx.fillRect(445, 162, 270, 9);
    });
    screen.emissiveMap = screen.map;
    screen.emissive.setScalar(0.64);
    return screen;
}

export function finishes(c: Carbody) {
    const sunset = c.id === 'boeing';
    const silver = c.id === 'breda';
    const solid = (color: number, roughness: number, metalness = 0, emissive = 0) =>
        new MeshStandardMaterial({ color, roughness, metalness, emissive, side: DoubleSide });
    const paint = (color: number, metalness = 0.2) => new MeshPhysicalMaterial({
        color, metalness, clearcoat: 0.54, roughness: 0.27, clearcoatRoughness: 0.14, side: DoubleSide,
    });
    const glass = new MeshPhysicalMaterial({
        color: 0x223545, roughness: 0.087, metalness: 0.29, transparent: true, depthWrite: false,
        side: DoubleSide, opacity: 0.53, clearcoat: 1, clearcoatRoughness: 0.06,
    });
    glass.forceSinglePass = true;
    const ink = c.id === 'siemens' ? '#ffffff' : '#171e26';
    const number = (end: string) => lettering(c.number + (sunset ? end.toLowerCase() : end), ink, silver ? '#d5dedf' : undefined);
    return {
        skin: paint(sunset ? 0xfffae9 : silver ? 0xbac0c4 : 0xe5eaed, silver ? 0.48 : 0.19),
        belt: paint(sunset ? 0xf8780c : silver ? 0xc62339 : 0xe52432),
        stripe: paint(sunset ? 0xcd3a17 : 0xb91e32),
        mask: paint(silver ? 0x444953 : 0x11171f),
        skirt: solid(sunset ? 0x4a3932 : silver ? 0x677078 : 0xb0b6bc, 0.43, 0.28),
        steel: solid(0xa2a8ad, 0.34, 0.69), bright: solid(0xdae0e4, 0.14, 0.91),
        iron: solid(0x3c4247, 0.51, 0.53), seal: solid(0x191c21, 0.72), rubber: solid(0x30343a, 0.63),
        glass, liner: solid(0xe2ded5, 0.63, 0, 0x555246),
        seats: solid(sunset ? 0x8d4c31 : silver ? 0x617386 : 0x757e82, 0.45),
        rail: solid(sunset ? 0xd3c8ac : 0xffbc22, 0.34, 0.16),
        tube: solid(0xfff5d9, 0.31, 0, 0xfff4d8), amber: solid(0xf16a0e, 0.2, 0.15, 0x893604),
        red: solid(0xd41924, 0.22, 0.16, 0xc10304), beam: solid(0xfff4dd, 0.2, 0.21, c.id === 'siemens' ? 0xe0f6ff : 0xffdda8),
        sign: sign(c), worm: worm(sunset ? '#fff9f0' : '#df1f2f'), desk: instruments(c),
        a: number('A'), b: number('B'), sideNumber: lettering(c.number, '#1b1e23'),
        warning: lettering('DO NOT PASS', '#091423', '#ffda14'), operator: lettering('sfmta.com', '#161d27'),
    };
}
export type Finishes = ReturnType<typeof finishes>;
