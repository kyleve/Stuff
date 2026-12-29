import { rectangle, type PlaceTile, type Polygon } from '../../rendering/geometry.ts';
import { broadway, courses } from '../broadway.ts';
import { broadway as broadwayDesign, colorsFor, type Design } from '../design.ts';
import { backgroundFor, isExpressWall, wallInfo } from './catalog.ts';
import { isCanarsieWall, isTrackWall } from './canarsie-catalog.ts';
import { canarsieWall, trackWall } from './canarsie.ts';
import { sheridanWall } from './sheridan.ts';
import { springExit, springStreet } from './lafayette.ts';
import { wallStreet } from './wall-street.ts';
import { columbiaWall } from './columbia.ts';
import { gruebyWall } from './grueby.ts';
import { columbusWall } from './columbus.ts';
import { canalWall } from './canal.ts';
import { pierWall } from './bushwick.ts';
import { dualArea, dualWall } from './dual.ts';
import { concourseBrick, indSquare, passagePitch, columnOrigin, wallTile, type Wall, type WallContext, type WallSubject } from './geometry.ts';
import { isMidtownWall } from './midtown-catalog.ts';
import { midtownWall } from './midtown.ts';
import { lowerLevel } from './lower-level.ts';
import { expressWall } from './express.ts';
import { fifthAvenue } from './fifth.ts';
import { isEighthWall } from './eighth-catalog.ts';
import { eighthWall, localPlatform } from './eighth.ts';
import { isMuseumWall } from './museum-catalog.ts';
import { museumWall } from './museum.ts';
import { jamaica } from './jamaica.ts';
import { trackside } from './trackside.ts';
import { isLandingWall } from './landing-catalog.ts';
import { landingWall } from './landing.ts';
import { indWall } from './ind.ts';
import { originalArea, originalWall } from './original.ts';
import { vintageArea, vintageWall } from './vintage.ts';
import { vintageWalls, type VintageWall } from './vintage-catalog.ts';
import { lostArea, lostWall } from './lost-walls.ts';
import { lostWalls, type LostWall } from './lost-catalog.ts';
import { platformArea, platformWall } from './platforms.ts';
import { platformWalls, type PlatformWall } from './platform-catalog.ts';
import { originalWalls, type OriginalWall } from './original-catalog.ts';
import { ventilation } from './ventilation.ts';
import { viaductArea, viaductWall } from './viaduct.ts';
import { irtArea, irtWall } from './irt.ts';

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
    if (isExpressWall(id)) return expressWall(id, design, subject);
    if (isMidtownWall(id)) return midtownWall(id, design, subject);
    if (isEighthWall(id)) return eighthWall(id, subject);
    if (isLandingWall(id)) return landingWall(id, subject);
    if (isMuseumWall(id)) return museumWall(id, subject);
    if (isTrackWall(id)) return trackWall(id, subject);
    if (isCanarsieWall(id)) return canarsieWall(id, subject);
    if (isOriginal(id)) {
        return { area: originalArea(id, subject), grid: 'brick', pitch: 4.5, draw: context => originalWall(id, context) };
    }
    if (isVintage(id)) {
        return { area: vintageArea(id, subject), grid: 'brick', pitch: 4.5, draw: context => vintageWall(id, context) };
    }
    if (isLost(id)) {
        const { grid, pitch } = lostWalls[id];
        return { area: lostArea(id, subject), grid, pitch, draw: context => lostWall(id, context) };
    }
    if (isPlatform(id)) {
        const ind = id === 'chelsea' || id === 'eighth50';
        const irt = id === 'bridge181' || id === 'ferry';
        return {
            area: platformArea(id, subject), grid: irt ? 'brick' : 'square', pitch: irt ? 4.5 : ind ? indSquare : 9,
            draw: context => platformWall(id, context),
        };
    }
    switch (id) {
        case 'caravels': return gruebyWall(subject, design.tablet === 'caravel');
        case 'lower42': case 'lowerTrack42': return lowerLevel(id, subject);
        case 'heightsGrilles': return ventilation(subject);
        case 'sugarHill': case 'parkWest': return localPlatform(subject);
        case 'uptownBrick': return { area: bounds, grid: 'longBrick', pitch: passagePitch / 1.2 };
        case 'inwood': case 'bridge175': return trackside(id, subject);
        case 'fifthLower': case 'fifthUpper': return fifthAvenue(design, subject);
        case 'jamaicaPlatform': return jamaica(subject);
        case 'stairHall': return { area: bounds, grid: 'square', pitch: passagePitch };
        case 'jamaicaPassage': return { area: bounds, grid: 'upright', pitch: passagePitch };
        case 'bushwickPier': return pierWall(subject);
        case 'viaduct':
            return { area: viaductArea(subject), grid: 'brick', pitch: 4.5, draw: viaductWall };
        case 'plain':
            return { area: bounds, grid: design.style === 'ind' ? 'square' : 'brick', pitch: design.style === 'ind' ? indSquare : 4.5 };
        case 'broadway': {
            if (design.tablet === 'panel') return { area: bounds, grid: 'brick', pitch: 4.5 };
            // Fit both ornaments and the original 14- and 9-course bands.
            const height = Math.max(116, bounds.height + 40);
            const scale = height / 116;
            const area = {
                x: bounds.x - 80 * scale, y: bounds.y + (bounds.height - height) / 2 - 2.5 * scale,
                width: bounds.width + 160 * scale, height,
            };
            return { area, grid: 'brick', pitch: 4.5, draw: broadwayWall };
        }
        case 'stockade': case 'wallGreen': return wallStreet(id, subject);
        case 'astor': case 'bleecker': case 'city':
            return { area: irtArea(id, subject), grid: 'brick', pitch: 4.5, draw: context => irtWall(id, context) };
        case 'spring1904': return springStreet(subject);
        case 'springExit': return springExit(subject);
        case 'columbia': case 'columbiaExit': return columbiaWall(id, subject);
        case 'columbus': return columbusWall(subject);
        case 'sheridan': return sheridanWall(subject);
        case 'canal': case 'canalBridge': return canalWall(id, subject);
        case 'prince': case 'cypress':
            return {
                area: dualArea(id, subject), grid: id === 'prince' ? 'brick' : 'square',
                pitch: id === 'prince' ? 4.5 : 9,
                draw: context => dualWall(id, context),
            };
        default:
            return indWall(id, subject);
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

// Each long edge meets two shorter edges in the neighboring course.
// Cut it at their joint before perturbing the corners. Otherwise the
// three vertices can move apart and leave a dark crack across a brick.
function brick(x: number, y: number, w: number, h: number, upright = false): Polygon {
    const right = x + w, bottom = y + h;
    if (upright) {
        const mid = y + h / 2;
        return [[x, y], [right, y], [right, mid], [right, bottom], [x, bottom], [x, mid]];
    }
    const mid = x + w / 2;
    return [[mid, y], [right, y], [right, bottom], [mid, bottom], [x, bottom], [x, y]];
}

// Above the amber stripe smaller bricks run vertically into the
// vault at 170 St, horizontally at 167 St. At a step the higher
// part of the stripe covers the short ends of the extra course.
// https://www.nycsubway.org/perl/show?90168
// https://commons.wikimedia.org/wiki/File:Reopening_of_167_St_on_the_B,_D_lines_(46701858951).jpg
function upperBricks({ crop, sign, tile, white }: WallContext, { bottom, bond, course: side }: NonNullable<Wall['upperBrick']>) {
    const span = Math.ceil((bottom - crop.y) / side);
    const first = Math.floor((crop.x - sign.x) / side);
    const last = Math.ceil((crop.x + crop.width - sign.x) / side);
    const lay = (col: number, row: number, w: number, h: number) => {
        const x = sign.x + col * side, y = bottom - (row + h) * side;
        tile(w === h ? rectangle(x, y, side, side) : brick(x, y, w * side, h * side, h > w), white);
    };
    if (bond === 'upright') {
        for (let col = first; col < last; col++) {
            if (col % 2) lay(col, 0, 1, 1);
            for (let row = col & 1; row < span; row += 2) lay(col, row, 1, 2);
        }
    } else {
        for (let row = 0; row < span; row++) {
            for (let col = first - ((first + row) & 1); col < last; col += 2) lay(col, row, 2, 1);
        }
    }
}

export function layWall(wall: Wall, design: Design, context: WallContext, place: PlaceTile) {
    const surfaceContext = wall.tiledFace?.(context) ?? context;
    const { sign, crop, tile, white } = surfaceContext;
    // The first white course below the name starts with a half
    // brick on the Concourse. The other bonds start with a full one.
    const stagger = wall.grid === 'concourseBrick' ? 0 : wall.grid === 'brick' || wall.grid === 'longBrick' ? 1 : undefined;
    const { width: w, height: h } = wallTile(wall);
    const bottom = crop.y + crop.height;
    const right = crop.x + crop.width;
    const id = backgroundFor(design);
    const { surface } = wallInfo(design);
    const replacement = context.customWall ? undefined : wall.replacement;
    const extend = id === 'broadway' && design.tablet === 'panel';
    // The Roman brick vault, elevated platform and period scenes each
    // draw their own surface to the edge of the crop.
    if (id !== 'city' && id !== 'viaduct' && id !== 'bushwickPier' && !isVintage(id)) {
        // The stripe beside Penn starts halfway down a wall square.
        // The white courses and the little 34s meet at its lower edge.
        const left = columnOrigin(sign.x, wall);
        const origin = sign.y + (wall.grid === 'halfRow' ? h / 2 : 0);
        const top = Math.max(wall.upperBrick?.bottom ?? crop.y, crop.y);
        for (let row = Math.floor((top - origin) / h); row * h + origin < bottom; row++) {
            const start = left - ((row & 1) === stagger ? w / 2 : 0);
            const y = row * h + origin;
            const behind = y >= sign.y && y + h <= sign.y + sign.height;
            if (extend && behind) continue;
            for (let col = Math.floor((crop.x - start) / w); col * w + start < right; col++) {
                const x = col * w + start;
                if (context.solid && behind && x >= sign.x && x + w <= sign.x + sign.width) continue;
                const face = stagger === undefined ? rectangle(x, y, w, h) : brick(x, y, w, h);
                if (wall.grid === 'concourseBrick') place(face, 'wall', 0, concourseBrick);
                else {
                    const stock = replacement?.(col, row);
                    tile(face, stock?.color ?? white, 0, stock?.surface ?? surface);
                }
            }
        }
    }
    if (wall.upperBrick && crop.y < wall.upperBrick.bottom) upperBricks(context, wall.upperBrick);
    if (extend) {
        courses(4 * Math.floor(crop.x / 4), 0, sign.height, place);
        courses(sign.width, 4 * Math.ceil(right / 4), sign.height, place);
    }
    wall.draw?.(context, surfaceContext);
}
