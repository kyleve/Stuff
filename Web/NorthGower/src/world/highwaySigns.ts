import { Color, Vector3 } from 'three';
import sites from './data/highwaySigns.json' with { type: 'json' };
import type { Elevation } from './elevation.ts';
import { nearestRoad, offset } from './roads.ts';
import { canvas, canvasMap } from './textures.ts';
import { tiles } from './tiles.ts';

const ink = '#101419', paper = '#fdfcf5', amber = '#ffb413', reverse = '#959997';
type Context = CanvasRenderingContext2D;

function label(ctx: Context, text: string, x: number, y: number, font: string, width: number) {
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    ctx.font = font;
    ctx.fillText(text, x, y, width);
}

function plate(ctx: Context, y: number, h: number, fill: string, back: boolean) {
    ctx.beginPath();
    ctx.roundRect(1, y + 1, 254, h - 2, 12);
    ctx.fillStyle = back ? reverse : fill;
    ctx.fill();
    if (back) return;
    ctx.strokeStyle = ink;
    ctx.lineWidth = 6;
    ctx.beginPath();
    ctx.roundRect(9, y + 9, 238, h - 18, 9);
    ctx.stroke();
}

function speed(face: 'limit' | 'ahead50' | 'begin50' | 'begin80', back: boolean) {
    const begin = face === 'begin50' || face === 'begin80';
    const ctx = canvas(256, begin ? 564 : 374);
    plate(ctx, 0, 374, paper, back);
    if (begin) plate(ctx, 378, 186, ink, back);
    if (!back) {
        ctx.fillStyle = ink;
        if (face === 'ahead50') {
            ctx.beginPath();
            for (const [x, y] of [[127, 23], [211, 79], [145, 79], [145, 105], [111, 105], [111, 79], [45, 79]]) {
                ctx.lineTo(x, y);
            }
            ctx.fill();
        } else {
            label(ctx, 'MAXIMUM', 128, 62, 'bold 40px Arial', 201);
        }
        label(ctx, face === 'begin80' ? '80' : '50', 128, 211, 'bold 210px Arial', 203);
        ctx.fillRect(9, 318, 238, 47);
        ctx.fillStyle = paper;
        label(ctx, 'km/h', 128, 345, 'bold 48px Arial', 176);
        if (begin) {
            label(ctx, 'BEGINS', 128, 437, 'bold 57px Arial', 208);
            label(ctx, 'DÉBUT', 128, 510, 'bold 57px Arial', 208);
        }
    }
    return canvasMap(ctx);
}

function detour(back: boolean) {
    const ctx = canvas(256, 640);
    plate(ctx, 0, 318, amber, back);
    plate(ctx, 322, 318, amber, back);
    if (!back) {
        ctx.fillStyle = ink;
        ctx.beginPath();
        ctx.arc(128, 108, 78, 0, Math.PI * 2);
        ctx.fill();
        ctx.fillStyle = paper;
        label(ctx, 'EDR', 128, 111, 'bold 53px Arial', 136);
        ctx.fillStyle = '#106344';
        ctx.beginPath();
        ctx.roundRect(30, 205, 196, 91, [23, 23, 10, 10]);
        ctx.fill();
        ctx.fillStyle = paper;
        label(ctx, '416', 128, 256, 'bold 88px Arial', 170);
        ctx.fillStyle = ink;
        label(ctx, 'SOUTH', 128, 382, 'bold 72px Arial', 199);
        label(ctx, 'SUD', 128, 582, 'bold 72px Arial', 176);
        ctx.beginPath();
        for (const [x, y] of [[81, 525], [82, 478], [130, 447], [116, 425], [186, 430],
            [157, 492], [145, 471], [112, 491], [112, 525]]) ctx.lineTo(x, y);
        ctx.fill();
    }
    return canvasMap(ctx);
}

function warning(face: string, back: boolean) {
    const ctx = canvas(384, 384);
    ctx.translate(192, 192);
    ctx.save();
    ctx.rotate(Math.PI / 4);
    ctx.fillStyle = back ? reverse : amber;
    ctx.beginPath();
    ctx.roundRect(-135, -135, 270, 270, 13);
    ctx.fill();
    if (!back) {
        ctx.strokeStyle = ink;
        ctx.lineWidth = 6;
        ctx.beginPath();
        ctx.roundRect(-126, -126, 252, 252, 10);
        ctx.stroke();
    }
    ctx.restore();
    if (!back) {
        ctx.strokeStyle = ctx.fillStyle = ink;
        ctx.lineWidth = 31;
        ctx.beginPath();
        if (face === 'junction' || face === 'junctionRight') {
            if (face === 'junctionRight') ctx.scale(-1, 1);
            ctx.moveTo(0, 100);
            ctx.lineTo(0, -76);
            ctx.moveTo(-97, -4);
            ctx.lineTo(0, -4);
            ctx.stroke();
            ctx.translate(0, -127);
        } else if (face === 'turn') {
            ctx.moveTo(-43, 93);
            ctx.lineTo(-43, 3);
            ctx.quadraticCurveTo(-43, -31, -12, -31);
            ctx.lineTo(57, -31);
            ctx.stroke();
            ctx.beginPath();
            ctx.lineWidth = 20;
            ctx.moveTo(-32, -24);
            ctx.lineTo(-52, -89);
            ctx.stroke();
            ctx.translate(108, -31);
            ctx.rotate(Math.PI / 2);
        } else {
            if (face === 'left') ctx.scale(-1, 1);
            ctx.moveTo(-37, 102);
            ctx.quadraticCurveTo(-37, -1, 21, -51);
            ctx.stroke();
            ctx.translate(61, -92);
            ctx.rotate(Math.PI / 4);
        }
        ctx.beginPath();
        ctx.moveTo(0, 0);
        ctx.lineTo(-44, 67);
        ctx.lineTo(44, 67);
        ctx.fill();
    }
    return canvasMap(ctx);
}

function welcome(back: boolean) {
    const ctx = canvas(768, 768);
    const cream = '#fff4de';
    const crest = () => {
        ctx.beginPath();
        ctx.moveTo(10, 145);
        ctx.quadraticCurveTo(88, 136, 85, 106);
        ctx.bezierCurveTo(155, 105, 169, 12, 384, 12);
        ctx.bezierCurveTo(599, 12, 613, 105, 683, 106);
        ctx.quadraticCurveTo(680, 136, 758, 145);
        ctx.lineTo(758, 348);
        ctx.quadraticCurveTo(690, 348, 683, 393);
        ctx.bezierCurveTo(617, 391, 593, 464, 384, 464);
        ctx.bezierCurveTo(175, 464, 151, 391, 85, 393);
        ctx.quadraticCurveTo(78, 348, 10, 348);
        ctx.closePath();
        ctx.fillStyle = back ? '#67524c' : '#92203a';
        ctx.fill();
        ctx.strokeStyle = cream;
        ctx.lineWidth = 10;
        ctx.stroke();
    };
    crest();
    // The separate notice board changes with the season. Leave its
    // inset clear instead of displaying a notice from the 2017 view.
    ctx.fillRect(10, 489, 748, 267);
    ctx.strokeRect(10, 489, 748, 267);
    if (!back) {
        ctx.fillStyle = cream;
        label(ctx, 'Welcome / Bienvenue', 384, 189, 'bold 55px Georgia, serif', 584);
        label(ctx, 'North Gower', 384, 297, 'italic bold 131px Georgia, serif', 624);
        for (const y of [93, 399]) {
            ctx.lineWidth = 4;
            ctx.beginPath();
            ctx.ellipse(384, y, 67, 21, 0, 0, Math.PI * 2);
            ctx.moveTo(218, y);
            ctx.lineTo(316, y);
            ctx.moveTo(452, y);
            ctx.lineTo(550, y);
            ctx.stroke();
        }
        ctx.strokeRect(44, 524, 680, 197);
        for (const x of [73, 695]) for (const y of [549, 677]) {
            ctx.beginPath();
            ctx.arc(x, y, 7, 0, Math.PI * 2);
            ctx.fill();
        }
    }
    return canvasMap(ctx);
}

function panel(face: string, back: boolean) {
    switch (face) {
        case 'village': return welcome(back);
        case 'limit': case 'ahead50': case 'begin50': case 'begin80': return speed(face, back);
        case 'detour': return detour(back);
        case 'turn': case 'junction': case 'junctionRight': case 'left': case 'right': return warning(face, back);
        default: throw new Error('Unrecognised sign ' + face);
    }
}

export function highwaySigns(elevation: Elevation) {
    const front = new Color(0xffffff), metal = new Color(0x8b9394), timber = new Color(0xd4c8b0);
    const faces = new Map([...new Set(sites.map(p => p.face))].map(face => [face, [panel(face, false), panel(face, true)]]));
    return tiles(sites, 185, (p, batch) => {
        const village = p.face === 'village';
        const warning = ['turn', 'junction', 'junctionRight', 'left', 'right'].includes(p.face);
        const width = village ? 1.98 : warning ? 1.23 : p.face === 'detour' ? 0.75 : 0.62;
        const [face, back] = faces.get(p.face)!;
        const h = width * face.image.height / face.image.width;
        const heading = nearestRoad(p).heading + (p.reverse ? 0 : Math.PI);
        const top = elevation(p) + p.height + h / 2;
        const v = (x: number, y: number, z: number) => {
            const q = offset(p, heading, x, z);
            return new Vector3(q.x, y, q.z);
        };
        // The entrance signs span banks. Bury each post at its own
        // footing while keeping both painted panels level.
        // The west-side 50 plate is bolted to the short cable pole.
        const footings = village ? [-0.67, 0.67] : p.onPole ? [] : [0];
        for (const x of footings) {
            const ground = elevation(offset(p, heading, x));
            const r = village ? 0.082 : 0.041;
            batch.surface().beam(v(x, ground - 0.16, 0), v(x, top - (village ? 0.41 : 0.13), 0),
                r, r, village ? timber : metal, village ? 4 : 6);
        }
        const w = width / 2;
        for (const map of [face, back]) {
            const z = (village ? 0.1 : p.onPole ? 0.18 : 0.059) + (map === face ? 0.009 : 0);
            batch.surface(map, true).quad(v(w, top - h, z), v(-w, top - h, z), v(-w, top, z), v(w, top, z), front);
        }
    });
}
