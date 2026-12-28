import { rectangle, type PlaceTile } from '../../rendering/geometry.ts';
import { broadway, courses } from '../broadway.ts';
import { broadway as broadwayDesign, colorsFor, type Design } from '../design.ts';
import type { View } from '../layout.ts';
import { backgroundFor } from './catalog.ts';
import { isCanarsieWall, isTrackWall } from './canarsie-catalog.ts';
import { canarsieWall, trackWall } from './canarsie.ts';
import { pierWall } from './bushwick.ts';
import { dualArea, dualWall } from './dual.ts';
import type { WallContext, WallSubject } from './geometry.ts';
import { indSquare } from '../ind-tablet.ts';
import { indArea, indWall } from './ind.ts';
import { originalArea, originalWall } from './original.ts';
import { vintageArea, vintageWall } from './vintage.ts';
import { vintageWalls, type VintageWall } from './vintage-catalog.ts';
import { lostArea, lostWall } from './lost-walls.ts';
import { lostWalls, type LostWall } from './lost-catalog.ts';
import { platformArea, platformWall } from './platforms.ts';
import { platformWalls, type PlatformWall } from './platform-catalog.ts';
import { originalWalls, type OriginalWall } from './original-catalog.ts';
import { viaductArea, viaductWall } from './viaduct.ts';
import { irtArea, irtWall } from './irt.ts';

interface Wall {
    area: View;
    pitch: number;
    square: boolean;
    draw?: (context: WallContext) => void;
}

function isVintage(id: string): id is VintageWall {
    return Object.hasOwn(vintageWalls, id);
}

function isLost(id: string): id is LostWall {
    return Object.hasOwn(lostWalls, id);
}

function isPlatform(id: string): id is PlatformWall {
    return Object.hasOwn(platformWalls, id);
}

function isOriginal(id: string): id is OriginalWall {
    return Object.hasOwn(originalWalls, id);
}

export function stationWall(design: Design, subject: WallSubject): Wall {
    const id = backgroundFor(design);
    const { bounds } = subject;
    if (isTrackWall(id)) return trackWall(id, subject);
    if (isCanarsieWall(id)) return canarsieWall(id, subject);
    if (isOriginal(id)) {
        return { area: originalArea(id, subject), square: false, pitch: 4.5, draw: context => originalWall(id, context) };
    }
    if (isVintage(id)) {
        return { area: vintageArea(id, subject), square: false, pitch: 4.5, draw: context => vintageWall(id, context) };
    }
    if (isLost(id)) {
        const { square, pitch } = lostWalls[id];
        return { area: lostArea(id, subject), square, pitch, draw: context => lostWall(id, context) };
    }
    if (isPlatform(id)) {
        const ind = id === 'chelsea' || id === 'eighth50';
        const irt = id === 'bridge181' || id === 'ferry';
        return {
            area: platformArea(id, subject), square: !irt, pitch: irt ? 4.5 : ind ? indSquare : 9,
            draw: context => platformWall(id, context),
        };
    }
    switch (id) {
        case 'bushwickPier': return pierWall(subject);
        case 'caravels':
            return {
                area: originalArea('columbus', subject), square: false, pitch: 4.5,
                draw: context => originalWall('columbus', context, true),
            };
        case 'viaduct':
            return { area: viaductArea(subject), square: false, pitch: 4.5, draw: viaductWall };
        case 'plain':
            return { area: bounds, square: design.style === 'ind', pitch: design.style === 'ind' ? indSquare : 4.5 };
        case 'broadway': {
            if (design.tablet === 'panel') return { area: bounds, square: false, pitch: 4.5 };
            // Fit both ornaments and the original 14- and 9-course bands.
            const height = Math.max(116, bounds.height + 40);
            const scale = height / 116;
            const area = {
                x: bounds.x - 80 * scale, y: bounds.y + (bounds.height - height) / 2 - 2.5 * scale,
                width: bounds.width + 160 * scale, height,
            };
            return { area, square: false, pitch: 4.5, draw: broadwayWall };
        }
        case 'astor': case 'bleecker': case 'stockade': case 'city':
            return { area: irtArea(id, subject), square: false, pitch: 4.5, draw: context => irtWall(id, context) };
        case 'prince': case 'canal': case 'cypress':
            return {
                area: dualArea(id, subject), square: id !== 'prince',
                pitch: id === 'prince' ? 4.5 : 9,
                draw: context => dualWall(id, context),
            };
        default:
            return { area: indArea(id, subject), square: true, pitch: indSquare, draw: context => indWall(id, context) };
    }
}

function broadwayWall({ area, crop, tile, white }: WallContext) {
    const colors = colorsFor(broadwayDesign);
    const scale = area.height / 116;
    const offset = (left: number): PlaceTile => (points, material, elevation) => {
        tile(points.map(([x, y]) => [left + x * scale, area.y + y * scale]),
            material === 'porcelain' ? white : colors[material], elevation);
    };
    const left = 4 * Math.floor(crop.x / (4 * scale));
    const right = 4 * Math.ceil((crop.x + crop.width) / (4 * scale));
    courses(left, right, 116, offset(0));
    for (const x of [area.x, area.x + area.width - 80 * scale]) {
        broadway(80, 116, 'ornament', offset(x));
    }
}

export function layWall(wall: Wall, design: Design, context: WallContext, place: PlaceTile) {
    const { sign, crop, tile, white } = context;
    const { pitch: h, square } = wall;
    const w = square ? h : 2 * h;
    const bottom = crop.y + crop.height;
    const right = crop.x + crop.width;
    const id = backgroundFor(design);
    const extend = id === 'broadway' && design.tablet === 'panel';
    // The Roman brick vault, elevated platform and period scenes each
    // draw their own surface to the edge of the crop.
    if (id !== 'city' && id !== 'viaduct' && id !== 'bushwickPier' && !isVintage(id)) {
        for (let row = Math.floor((crop.y - sign.y) / h); row * h + sign.y < bottom; row++) {
            const start = sign.x - (square ? 0 : ((row & 1) * w) / 2);
            const y = row * h + sign.y;
            const behind = y >= sign.y && y + h <= sign.y + sign.height;
            if (extend && behind) continue;
            for (let col = Math.floor((crop.x - start) / w); col * w + start < right; col++) {
                const x = col * w + start;
                if (design.tablet !== 'stepped' && behind && x >= sign.x && x + w <= sign.x + sign.width) continue;
                tile(rectangle(x, y, w, h), white);
            }
        }
    }
    if (extend) {
        courses(4 * Math.floor(crop.x / 4), 0, sign.height, place);
        courses(sign.width, 4 * Math.ceil(right / 4), sign.height, place);
    }
    wall.draw?.(context);
}
