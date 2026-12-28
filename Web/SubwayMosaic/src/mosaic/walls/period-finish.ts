import { noise } from '../../rendering/noise.ts';
import type { Mosaic, Tile } from '../layout.ts';
import { colorsFor, groutColor, paintFinish } from '../design.ts';
import type { TileRelief } from '../render.ts';
import { backgroundFor } from './catalog.ts';
import { westEndGlass, westEndReflection, woodsideBulb, woodsideSky } from './vintage-catalog.ts';
import { platformDepth } from './platform-depth.ts';

const { abs, exp, max, min, sin } = Math;
const warm = [1, .89, .7], cool = [.83, .94, 1];
const haze = [156, 112, 60];
const mod = (v: number, period: number) => v - Math.floor(v / period) * period;

function ramp(value: number, width: number) {
    const t = max(0, min(1, value / width + .5));
    return t * t * (3 - 2 * t);
}

// Measure the actual four edges of each glazed block. The corners move
// slightly during layout, and a single brush stroke can cross a joint.
function blockSeam(blocks: Tile[], width: number, x: number, y: number) {
    const index = max(0, min(blocks.length - 1, Math.floor(x * blocks.length / width)));
    const [a, b, c, d] = blocks[index].shape;
    return min(
        abs(x - a[0] - (d[0] - a[0]) * (y - a[1]) / (d[1] - a[1])),
        abs(x - b[0] - (c[0] - b[0]) * (y - b[1]) / (c[1] - b[1])),
        abs(y - a[1] - (b[1] - a[1]) * (x - a[0]) / (b[0] - a[0])),
        abs(y - d[1] - (c[1] - d[1]) * (x - d[0]) / (c[0] - d[0])),
    );
}

// The same upright polygons that describe ceramic cuts can also describe
// paint on a steel plate. Keep their IDs for repainting, but light the
// inscription and the enamel beneath it as one uninterrupted surface.
export function periodFinish(mosaic: Mosaic, pixels: Uint8ClampedArray, relief: TileRelief) {
    const { design, width, height, inset } = mosaic;
    const { wear, tablet, lighting = 'station' } = design;
    const background = backgroundFor(design);
    const finish = paintFinish(tablet);
    const plate = finish === 'enamel', painted = finish === 'painted', stencil = finish === 'stencil';
    const screen = background === 'westEnd', outside = background === 'woodside';
    const depth = platformDepth(design);
    if (!finish && !screen && !depth) return;

    const gloss = (design.gloss ?? .5) * 2;
    const exposure = .6 + (design.light ?? .5) * .8;
    const sun = lighting === 'night' || lighting === 'studio' ? 0 : lighting === 'daylight' ? .85 : 1;
    // One sky spans all the backing polygons. Sample the chosen wall
    // color once so their individual tints cannot introduce seams.
    const blue = outside ? parseInt(colorsFor(design).wall.slice(1), 16) : 0;
    const zenith = [(blue >> 16) - 94, (blue >> 8 & 255) - 75, (blue & 255) - 38];
    const slope = lighting === 'sunset' ? -.64 : .82;
    const lip = height + inset;
    const blocks = painted ? mosaic.tiles.filter(tile => tile.material === 'field' && tile.elevation === 1.5) : [];
    const jointColor = painted ? parseInt(groutColor(design).slice(1), 16) : 0;
    const mortar = [jointColor >> 16, (jointColor >> 8) & 255, jointColor & 255];
    const center = width / 2;
    const bench = lip + 15;
    const left = -inset;
    const right = width + inset;

    return function shade(tile: Tile, i: number, x: number, y: number, edge: number, bevel: number,
        cloud: number, rough: number, fleck: number, dust: number, offCenter: number) {
        const { material, elevation, rgb } = tile;
        const grit = cloud * 3 + rough * 6 + fleck * 5;
        let level: number, matte: number;
        if (material !== 'wall') {
            // A normal mosaic can share the windscreen. Its tesserae, plus
            // separate arrows or artwork below a plate, still use grout.
            if (!finish || y > height + .2) return false;
            const distance = min(x, width - x, y, height - y);
            const face = material === 'letter' || material === 'field';
            const damage = plate && distance < 2
                ? ramp(noise(.26 * x, .8 * y) + .34 * cloud + .18 * rough + .1 * fleck
                    - .72 + wear * .82, .13) * min(1, wear * 3) : 0;
            // A long highlight bends slightly over fired enamel. Paint lies
            // flush with the face so the reflection continues across the ink.
            const bend = noise(x * .06, y * .04);
            const line = y - height * .33 - (x - center) * .057 + bend * .85;
            const band = .65 + .35 * sin(x * .024 + 1);
            const shine = stencil ? 0 : gloss * ((4 + 16 * band) * exp(-line * line / 13)
                + 2.5 * exp(-line * line / 1.3) + (7 + 8 * bend) * band);
            const joint = painted ? 1 - ramp(blockSeam(blocks, width, x, y) - .125, .15) : 0;
            const fade = 1 - .24 * wear * wear;
            const rolled = plate ? .65 + .35 * ramp(distance - 1.2, .55) : 1;
            for (let c = 0; c < 3; c++) {
                const base = face ? (rgb[c] * .96 + shine * cool[c] + 4 * bend) * fade
                    : rgb[c] + bevel * .72;
                const steel = (65 + grit + .13 * rgb[c]) * warm[c];
                const color = rolled * (base * (1 - damage) + damage * steel);
                pixels[4 * i + c] = exposure * (color * (1 - joint) + joint * (.72 * mortar[c] + grit)
                    + rough * 4 - wear * 9 * cloud + dust * 7);
            }
            level = (face ? 221 : 133 + elevation * 47 - edge * 24) - 31 * damage - 78 * joint + bend * 5;
            matte = stencil ? .69 : .43 - gloss * .13 + damage * .3 + .024 * rough;
        } else if (screen) {
            // West End, 1949. The two recessed layers form the glass
            // and its reflection in each of the four panes of a bay.
            const glass = elevation === westEndGlass || elevation === westEndReflection;
            const seat = y >= bench && y < bench + 24 && abs(x - center) < 62;
            const grain = seat ? noise(x * .29, y * 8) * 13 + noise(x * .08, y * 3) * 21
                : noise(x * 3, y * .23) * 9 + noise(x * 1.8, y * .06) * 6;
            // The bench stands forward of the windscreen. Its slats intercept
            // the shadows of the overhead steel several inches earlier.
            const phase = mod(x - slope * y + .15 * cloud + 1.9 * elevation + (seat ? 5.7 : 0) - 5, 70);
            const shaft = sun * ramp(phase - 2.4, 2.25) * ramp(59.8 - phase, 2.4)
                * (1 - .49 * ramp(1.33 - abs(phase - 32), 1.55))
                * (.075 + .925 * ramp(y - lip - 4 + .12 * (x - center) + (seat ? 5 : 0), 5.8));
            const base = (.54 + .21 * noise(.1 * x, .08 * y)) * (1 - .18 * edge);
            const sunlight = shaft * (1 + .28 * noise(.027 * x, .024 * y));
            const shadow = y > lip && x >= left && x <= right ? .72 * exp(-(y - lip) * .62) : 0;
            const pane = glass ? 227 + 19 * noise(x * .05, y * .03) + 5 * cloud + 10 * tile.tiltY : 0;
            for (let c = 0; c < 3; c++) {
                const diffuse = (rgb[c] + grain + grit + bevel * .9) * base + 7 * cool[c];
                const direct = (.66 * rgb[c] + 48 + grain * .81 + grit * .65 + bevel * .36) * sunlight * warm[c];
                const color = glass ? pane * cool[c] : (diffuse + direct) * (1 - shadow);
                pixels[4 * i + c] = exposure * (color + dust * 14) * (1 - .14 * offCenter ** 2);
            }
            level = glass ? 74 : 118 + 32 * elevation - 18 * edge + .48 * grain;
            matte = glass ? .36 : .68 - .08 * gloss;
        } else if (outside) {
            // Woodside. The glazing of a tiled wall would put a fluorescent
            // streak right through the sky. Only the steel post catches it.
            const sky = elevation === woodsideSky;
            const horizon = ramp(y + inset + 34, 106);
            const bulb = elevation === woodsideBulb;
            const spot = max(0, 1 - abs(tile.x - x) * .33);
            const ambient = .86 + sun * .14;
            const night = lighting === 'night';
            const skyNoise = sky ? noise(x * .032, y * .09) * 5 : 0;
            for (let c = 0; c < 3; c++) {
                const air = max(0, zenith[c] + horizon * haze[c]) * (night ? .31 : 1);
                const steel = rgb[c] * (ambient + .16 * sun * (x < tile.x ? 1 : -.8))
                    + bevel * .52 + spot * 17 * gloss + grit;
                const color = sky ? air + skyNoise : elevation < .5
                    ? .81 * rgb[c] + .19 * air + grit + 14 * warm[c] * sun
                    : bulb && night ? 245 * warm[c] : steel;
                pixels[4 * i + c] = exposure * color + dust * 6;
            }
            level = sky ? 40 : elevation < .5 ? 59 : 122 + elevation * 30 - edge * 18;
            matte = elevation < .5 ? 1 : .64 - .1 * gloss;
        } else if (depth) {
            // The tiled face belongs to the same plane as the lettering.
            // The platform beyond it uses the softer light across the tracks.
            if (background === 'bushwickPier' && elevation === 1) return false;
            const distant = elevation < depth;
            const column = elevation >= 1;
            const lateral = abs(x - center);
            const steel = background === 'continental' || background === 'westFourth' || background === 'bushwickPier';
            const along = x - .065 * y;
            const bounce = noise(x * .14, y * .027);
            const glint = exp(-.012 * (mod(along, 63) - 17) ** 2) * (.65 + .35 * bounce);
            const brush = steel ? noise(x * .04, y * 4.6) * 9 : 0;
            const grime = 16 * wear * noise(x * .52, y * .045) + wear * grit;
            // The plate masks the ceiling light on its support. Recess the
            // post against the brighter door and window reflections behind it.
            const shadow = column && lateral < width / 2 + 1 && y > lip
                ? .6 * exp(-(y - lip) * .74) : 0;
            const gleam = distant ? (9 + 54 * glint) * gloss : bevel * .65;
            const light = distant ? .93 + .18 * bounce : .88 + .16 * sin(x * .16) + .2 * bounce;
            for (let c = 0; c < 3; c++) {
                const lamp = (steel ? cool[c] : warm[c]) * gleam;
                const color = (rgb[c] * light + lamp + grime + brush + dust * 9) * (1 - shadow);
                pixels[4 * i + c] = exposure * color * (1 - .09 * offCenter ** 2);
            }
            level = distant ? 58 : 108 + elevation * 42 - 16 * edge + 2 * rough;
            matte = distant ? .95 : .72 - .16 * gloss;
        } else return false;
        pixels[4 * i + 3] = 255;
        relief.data[2 * i] = level;
        relief.data[2 * i + 1] = 255 * matte;
        return true;
    };
}
