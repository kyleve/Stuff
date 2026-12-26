import { rinkEdge, tennis, tennisEdge } from './parkGrounds.ts';
import { fromHall } from './recreationSite.ts';
import type { Point } from './roads.ts';

const rectangle = (x: number, z: number, w: number, d: number) =>
    [[-w, -d], [w, -d], [w, d], [-w, d], [-w, -d]].map(([a, b]) => fromHall(x + a, z + b));

function infield(x: number, z: number, radius: number, west: number, south: number) {
    // The flat sides run along the two fences beside the dugouts.
    return Array.from({ length: 52 }, (_, i) => {
        const a = i * Math.PI / 26;
        return fromHall(Math.max(west, x + radius * Math.cos(a)), Math.min(south, z + radius * Math.sin(a)));
    });
}

const infields = [infield(157.82, -60.91, 16.55, 144, -46.34), infield(159.12, 23.16, 17.32, 144.1, 38.76)];
const sand = [
    [67.33, -48.49], [79.04, -47.9], [88.13, -42.29], [98.6, -41.32], [99.21, -32.11],
    [97.86, -31.06], [96.91, -20.24], [71.42, -21.47], [66.8, -22.65], [65.91, -33.44],
].map(([x, z]) => fromHall(x, z));

const net = -96.7;
const tennisPaint = tennis.map(x => rectangle(x, net, 5.485, 11.89));
const basketball = rectangle(-5.61, -49.09, 7.42, 10.86);
export const parkSurfaces = [
    ...infields.map(edge => ({ edge, color: '#af9468', mask: '#00ffff' })),
    { edge: sand, color: '#998367', mask: '#00ebff' },
    { edge: tennisEdge, color: '#974e43', mask: '#ffff00' },
    ...tennisPaint.map(edge => ({ edge, color: '#437660', mask: '#ffff80' })),
    { edge: rinkEdge, color: '#a9a398', mask: '#fff4ae' },
    { edge: basketball, color: '#6494ab', mask: '#ffffff' },
];

export function paintPark(ctx: CanvasRenderingContext2D, path: (edge: Point[]) => void) {
    for (const area of parkSurfaces) {
        path(area.edge);
        ctx.fillStyle = area.mask;
        ctx.fill();
    }
    for (const line of [
        [[95, -22.42], [101, -18.51], [116, -18.23]],
        [[129.9, -32.65], [138.47, -46.54], [145.1, -51.24]],
        [[128.2, 23.08], [145.9, 23.19]],
        [[137.4, 32.85], [143.9, 32.81], [153.43, 42.42], [167.66, 42.58]],
    ]) {
        path(line.map(([x, z]) => fromHall(x, z)));
        ctx.lineWidth = 2.43;
        ctx.strokeStyle = '#00f3ff';
        ctx.stroke();
    }
    // The terrain mask is otherwise opaque. Tag each sports surface
    // once in alpha while preserving its gravel or asphalt channels.
    ctx.globalCompositeOperation = 'destination-out';
    ctx.fillStyle = 'rgba(0,0,0,0.5)';
    for (const edge of [...infields, sand, tennisEdge, basketball]) {
        path(edge);
        ctx.fill();
    }
    ctx.globalCompositeOperation = 'source-over';
}

export const courtLines = [...tennisPaint, basketball];
export const yellowLines: Point[][] = [];
for (const x of tennis) {
    for (const s of [-1, 1]) {
        courtLines.push([fromHall(x + s * 4.115, net - 11.89), fromHall(x + s * 4.115, net + 11.89)]);
        courtLines.push([fromHall(x - 4.115, net + s * 6.4), fromHall(x + 4.115, net + s * 6.4)]);
    }
    courtLines.push([fromHall(x, net - 6.4), fromHall(x, net + 6.4)]);
}
for (const x of [-10.5, 4.12, 18.75, 29.8, 37.04]) {
    for (const s of [-1, 1]) {
        const z = net + s * 8.76;
        yellowLines.push(rectangle(x, z, 3.05, 6.7));
        for (const sign of [-1, 1]) {
            const side = z + sign * 2.13;
            yellowLines.push([fromHall(x - 3.05, side), fromHall(x + 3.05, side)]);
            yellowLines.push([fromHall(x, side), fromHall(x, z + sign * 6.7)]);
        }
    }
}
courtLines.push([fromHall(-13.03, -49.09), fromHall(1.81, -49.09)]);
for (const s of [-1, 1]) {
    const end = -49.09 + s * 10.86;
    courtLines.push(rectangle(-5.61, end - s * 2.62, 2.25, 2.62));
    yellowLines.push(Array.from({ length: 23 }, (_, i) => {
        const angle = Math.PI * i / 22;
        return fromHall(-5.61 + Math.cos(angle) * 5.68, end - s * (1.34 + Math.sin(angle) * 5.68));
    }));
}
