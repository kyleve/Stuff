import { rectangle, type Point } from '../../rendering/geometry.ts';
import { disc, indSquare as pitch, type WallContext } from './geometry.ts';
import type { Projection } from './perspective.ts';

export interface TunnelEdge {
    paint: string;
    draw: (front: WallContext, left: number, join: number, span: number) => void;
}

// The tunnel runs along the platform. A course near the spring line
// is farther from the viewer than the lettering or the top of the wall.
// Measure depth along a circular section in units of one fired square.
// https://commons.wikimedia.org/wiki/File:Fulton_St_wall_vc.jpg
// https://commons.wikimedia.org/wiki/File:Fulton_Street_Station_January_2025_001.jpg
export interface Bore {
    radius: number;
    center: number;
    above: number;
    lining?: 'steel' | 'plaster';
    edge?: TunnelEdge;
}

export function boreWall({ radius, center }: Bore, { distance, middle: axis }: Projection) {
    const reach = radius * Math.cos(center / radius);
    return (context: WallContext): WallContext => {
        const { sign, crop } = context;
        // The editable squares are flat. Ease into the round wall in
        // the surrounding course. Farther along the platform, repeated
        // captions follow the same slope as their neighboring tiles.
        const project = ([x, y]: Point): Point => {
            const height = y - sign.y;
            const inSign = Math.max(0, Math.min(sign.height, height));
            const outside = height - inSign;
            const side = Math.max(sign.x - x, x - sign.x - sign.width);
            const curve = Math.min(1, Math.max(Math.abs(outside), side / 2) / pitch);
            if (!curve) return [x, y];
            const course = outside / pitch + inSign / sign.height - .5;
            const angle = Math.min(Math.PI / 2, Math.abs(course - center) / radius);
            const depth = radius * Math.cos(angle) - reach;
            return [x - curve * (x - axis) * depth / (distance + depth), y];
        };
        // Include the columns that can project into the frame at the
        // deepest course. Crop changes must never move the optical axis.
        const expand = 1 + (radius - reach) / distance;
        const x = axis + (crop.x - axis) * expand;
        return {
            ...context,
            crop: { ...crop, x, width: crop.width * expand },
            tile: (shape, ...args) => context.tile(shape.map(project), ...args),
            fired: (shape, ...args) => context.fired(shape.map(project), ...args),
            overhang: (shape, ...args) => context.overhang(shape.map(project), ...args),
            stencil: (shape, ...args) => context.stencil(shape.map(project), ...args),
        };
    };
}

// The vault here runs parallel to the track. A narrow cable hangs
// along the dark lip above the last white course.
// https://commons.wikimedia.org/wiki/File:Fulton_St_tunnel_vc.jpg
export function tunnelLip(context: WallContext, { above, lining = 'plaster', edge }: Bore) {
    const { sign, crop, tile, overhang } = context;
    const paint = edge?.paint ?? '#1c191e';
    const y = sign.y - (above + .2) * pitch;
    if (crop.y > y + 2 * pitch) return;
    const span = 14 * pitch;
    const center = sign.x + sign.width / 2;
    const first = Math.floor((crop.x - center) / span);
    // The cast panels have a fixed height. Extending a single
    // rectangle up to the crop would change its center, which sets
    // the metal grain and the direction of the reflected light.
    const rows = Math.max(1, Math.ceil((y - crop.y) / span));
    for (let i = first; center + i * span < crop.x + crop.width; i++) {
        const left = center + i * span, mount = left + span / 2;
        const rail = (top: number, height: number) => rectangle(left, y + top * pitch, span, height * pitch);
        for (let row = 1; row <= rows; row++) {
            tile(rectangle(left, y - row * span, span, span), paint, .04, lining);
        }
        if (edge) {
            edge.draw(context, left, y, span);
            continue;
        }
        tile(rail(-2.15, .081), '#211d21', .1, 'plaster');
        overhang(rail(-.28, .59), '#19151a', .59, { kind: 'soffit', reach: 1.64 * pitch });
        tile(rail(-.14, .21), '#332c30', .72, 'plaster');
        tile(rail(.07, .12), '#211c1f', .73, 'plaster');
        tile(rectangle(mount - .123 * pitch, y - 1.1 * pitch, .246 * pitch, 1.3 * pitch), '#21191a', .83, 'plaster');
        tile(disc(mount, y - 1.02 * pitch, .161 * pitch), '#171415', .86, 'plaster');
        tile(disc(mount, y + .08 * pitch, .084 * pitch), '#78665f', .89, 'plaster');
    }
}
