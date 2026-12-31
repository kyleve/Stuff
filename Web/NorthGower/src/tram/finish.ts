import { DoubleSide, MeshPhysicalMaterial, MeshStandardMaterial } from 'three';
import { label } from '../car/parts.ts';

const ink = '#123f82';
const ivory = '#f5f9ff';

function operator(color: string) {
    return label(512, 176, ctx => {
        ctx.fillStyle = color;
        // Two swept tracks, offset by half a bend.
        for (const path of [
            [[0, 49], [58, 49], [137, 3], [137, 46], [63, 89], [0, 89]],
            [[0, 111], [63, 111], [141, 67], [205, 67], [205, 107], [147, 107], [70, 151], [0, 151]],
            [[81, 169], [155, 126], [205, 126], [205, 166], [162, 166], [81, 211]],
        ]) {
            ctx.beginPath();
            for (const [x, y] of path) ctx.lineTo(x, 0.83 * y);
            ctx.fill();
        }
        ctx.font = '900 125px Arial, sans-serif';
        ctx.fillText('GVB', 225, 131, 286);
    });
}

function number(color: string) {
    return label(256, 96, ctx => {
        ctx.fillStyle = color;
        ctx.textAlign = 'center';
        ctx.font = 'bold 109px Arial, sans-serif';
        ctx.fillText('3048', 128, 87);
    });
}

// Keep the amber pixels, black backing and traditional Amsterdam line
// colours together so even a small mip level reads as a single sign.
function destination(end: boolean) {
    const sign = label(1024, end ? 382 : 148, ctx => {
        ctx.fillStyle = '#090f15';
        ctx.fillRect(0, 0, 1024, ctx.canvas.height);
        if (end) {
            ctx.fillStyle = '#28eb6b';
            ctx.fillRect(383, 39, 125, 63);
            ctx.fillStyle = '#ffed0d';
            ctx.fillRect(383, 102, 125, 63);
        }
        ctx.fillStyle = '#ff9517';
        ctx.textAlign = 'center';
        ctx.font = end ? 'bold 214px Arial, sans-serif' : 'bold 136px Arial, sans-serif';
        ctx.fillText('5', end ? 595 : 64, end ? 181 : 120, end ? 104 : 76);
        ctx.font = 'bold 126px Arial, sans-serif';
        ctx.fillText('Westergasfabriek', end ? 512 : 575, end ? 325 : 111, end ? 919 : 852);
        ctx.fillStyle = 'rgba(10, 12, 18, 0.46)';
        for (let x = 0; x < 1024; x += 9) ctx.fillRect(x, 0, 2, ctx.canvas.height);
        for (let y = 0; y < ctx.canvas.height; y += 9) ctx.fillRect(0, y, 1024, 2);
    });
    sign.emissiveMap = sign.map;
    sign.emissive.setRGB(2.4, 2.4, 2.4);
    sign.metalness = 0;
    sign.roughness = 0.76;
    return sign;
}

export function finishes() {
    const solid = (color: number, roughness: number, metalness = 0) =>
        new MeshStandardMaterial({ color, roughness, metalness, side: DoubleSide });
    const coach = (color: number) => new MeshPhysicalMaterial({
        color, roughness: 0.255, metalness: 0.17, clearcoat: 0.66, clearcoatRoughness: 0.095, side: DoubleSide,
    });
    const glass = new MeshPhysicalMaterial({
        color: 0x324d62, roughness: 0.083, metalness: 0.31, transparent: true, depthWrite: false,
        side: DoubleSide, opacity: 0.47, clearcoat: 1, clearcoatRoughness: 0.067,
    });
    glass.forceSinglePass = true;
    const lit = (color: number, emissive: number) =>
        new MeshStandardMaterial({ color, emissive, roughness: 0.24, metalness: 0.22, side: DoubleSide });
    return {
        white: coach(0xf4f6f7), blue: coach(0x0755ad), surround: coach(0x0b141e), glass,
        black: solid(0x13171b, 0.64), iron: solid(0x333b43, 0.49, 0.51),
        seal: solid(0x272932, 0.71), metal: solid(0xb6bec8, 0.36, 0.69),
        liner: lit(0xb7bcc2, 0x53555a), seat: lit(0x174285, 0x102852), rail: lit(0xffc92e, 0x5a4004),
        tube: lit(0xfffcec, 0xfffbe4), amber: lit(0xe77819, 0x944000),
        beam: lit(0xd8f4ff, 0xf0faff), red: lit(0xaf1013, 0x9e0604),
        operator: operator(ink), inverse: operator(ivory), number: number(ink), fleet: number(ivory),
        sign: destination(true), sideSign: destination(false),
    };
}
export type Finishes = ReturnType<typeof finishes>;
