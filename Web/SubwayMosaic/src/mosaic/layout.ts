import { mountFixture, wallInfo } from './walls/catalog.ts';
import { plastered, wallTile, type MountedFixture, type Overhang, type PaintCoat, type Stencil, type WallContext, type WallSurface } from './walls/geometry.ts';
import { layWall, stationWall } from './walls/wall.ts';
import { historicTablet } from './heritage.ts';
import {
    glassTile, random, rectangle, type Glass, type Material, type PlaceTile, type Point, type Polygon, type TileFace,
} from '../rendering/geometry.ts';
import { indFrame } from './ind/frames.ts';
import { colorsFor, groutColor, irtExit, isCanal, isCanarsie, isHistoricTablet, isIrtGlass, paintFinish, type Design, type Palette } from './design.ts';
import { noise } from '../rendering/noise.ts';
import { indPitch } from './ind.ts';
import { indTablet } from './ind-tablet.ts';
import { surround } from './surround.ts';
import { sheridanTablet } from './dual/sheridan.ts';
import { canalTablet } from './dual/canal.ts';
import { canarsieTablet } from './canarsie.ts';
import { mixedGlass } from './glass-colors.ts';
import { irtGlassTablet } from './irt/tablet.ts';
import { irtFrame, irtInset } from './irt-frame.ts';
import { nameLine, placeLine } from './lines.ts';
import { diamond, placeExtras, type TabletLayout } from './directions.ts';
import type { Size } from '../rendering/size.ts';

export { balanceLines } from './lines.ts';

export interface Tile {
    shape: Polygon;
    material: Material;
    stencil?: Stencil;
    wallSurface?: WallSurface;
    paintEdge?: PaintCoat['edge'];
    glass?: Glass;
    ceramicJoint?: number;
    grout?: Readonly<Tile['rgb']>;
    cast?: true | 'faience';
    troweled?: true;
    x: number;
    y: number;
    rgb: [number, number, number];
    tiltX: number;
    tiltY: number;
    gloss: number;
    elevation: number;
}
export interface Mosaic {
    design: Design;
    tiles: Tile[];
    // A mounted panel can sit below a steel post, while an added
    // direction sits in front of it. Map visible tile indices back to
    // the uninterrupted sequence used by the brush and saved links.
    paintRanges: { start: number; end: number; offset: number }[];
    width: number;
    height: number;
    inset: number;
    bounds: View;
    wallArea: View;
    horizon?: number;
    platformArea?: View;
    wallTile: Size;
    fixture?: MountedFixture;
    overhangs: Overhang[];
    backing: View[];
    frame: ExportFrame;
}

export type Origin = { x: number; y: number };
export type View = Origin & Size;

// All measurements are relative to the upper-left corner of the colored field.
const crops = {
    compact: { aspect: 1.8, minimum: 112 },
    studio: { aspect: 2.1, minimum: 120 },
    wide: { aspect: 2.9, minimum: 145 },
};
export type Preview = keyof typeof crops;

export interface ExportFrame {
    margin?: number;
    wallpaper?: Size;
    exact?: Size;
}

export function framing(mosaic: Mosaic, wall: boolean, preview?: Preview): View {
    // Only the crop changes. Use the original wall area for
    // illumination and the positions of the wall's fixtures.
    const box = wall ? mosaic.platformArea ?? mosaic.wallArea : mosaic.bounds;
    const cx = box.x + box.width / 2;
    const cy = box.y + box.height / 2;
    if (preview && !mosaic.frame.exact) {
        const { aspect, minimum } = crops[preview];
        // Single-course number tiles can occupy just two squares.
        // Fit the caption and its surroundings to the available preview.
        const width = Math.max(indFrame(mosaic.design.tablet)?.form === 'squares' ? 0 : minimum,
            box.width + 12, (box.height + 10) * aspect);
        const height = width / aspect;
        return { x: cx - width / 2, y: cy - height / 2, width, height };
    }
    return exportFrame(box, wall, mosaic.frame, mosaic.wallTile.height);
}

export function exportFrame(box: View, wall: boolean, frame: ExportFrame, pitch: number): View {
    const cx = box.x + box.width / 2;
    const cy = box.y + box.height / 2;
    const { margin = 1, exact, wallpaper } = frame;
    const padding = wall ? margin * pitch : 0;
    const screen = exact ?? (wall ? wallpaper : undefined);
    if (!screen) {
        if (!wall) return box;
        return {
            x: box.x - padding, y: box.y - padding,
            width: box.width + 2 * padding, height: box.height + 2 * padding,
        };
    }
    // A fixed frame must grow on both axes together. Measure all the cuts
    // before adding the margin so even an overhanging arrow stays in frame.
    const ratio = screen.width / screen.height;
    const clock = wall && wallpaper && ratio < 1;
    const paddedHeight = box.height + 2 * padding;
    // In portrait the top third is for the clock. Keep the sign centered
    // at 57% of the screen with room above and below it, even for tall art.
    const center = clock ? 0.57 : 0.5;
    const usable = clock ? 2 * (center - 1 / 3) : 1;
    const height = Math.max((box.width + 2 * padding) / ratio, paddedHeight / usable);
    const width = height * ratio;
    return { x: cx - width / 2, y: cy - height * center, width, height };
}

function dualFrame(width: number, height: number, tile: PlaceTile) {
    surround(width, height, 0, 1, 1, 'accent', tile);
    surround(width, height, 1, 1, 1, 'trim', tile);
    surround(width, height, 2, 1, 1, 'trim', tile);
    surround(width, height, 3, 1, 1, 'rim', tile);
    surround(width, height, 4, 4, 8, 'outer', tile);
}

function wallCrop(mosaic: Mosaic): View {
    const frames = [framing(mosaic, true), framing(mosaic, true, 'wide'), framing(mosaic, true, 'compact')];
    // Keep the cut edges outside the frame, including the strip of
    // out-of-focus wall that contributes to the last visible pixels.
    const pad = 1 + (wallInfo(mosaic.design).blur?.radius ?? 0);
    const top = Math.min(...frames.map(view => view.y)) - pad;
    const bottom = Math.max(...frames.map(view => view.y + view.height)) + pad;
    const left = Math.min(...frames.map(view => view.x)) - pad;
    const right = Math.max(...frames.map(view => view.x + view.width)) + pad;
    return { x: left, y: top, width: right - left, height: bottom - top };
}

// Measure the cut pieces rather than assuming the main tablet is widest.
// A short name can have long directions and a motif extending past both ends.
function bounds(tiles: Tile[]): View {
    let left = Infinity, top = Infinity, right = -Infinity, bottom = -Infinity;
    for (const { shape } of tiles) {
        for (const [x, y] of shape) {
            left = Math.min(left, x);
            top = Math.min(top, y);
            right = Math.max(right, x);
            bottom = Math.max(bottom, y);
        }
    }
    return { x: left, y: top, width: right - left, height: bottom - top };
}

// Grout fills the joints inside each sign. Keep its outer edge under the
// perimeter tiles so their irregular cuts still define the silhouette.
function groutBed({ x, y, width, height }: View): View {
    const inset = 0.15;
    return { x: x + inset, y: y + inset, width: width - 2 * inset, height: height - 2 * inset };
}

function placer(
    tiles: Tile[], colors: Palette, design: Design, layer: 'tile' | 'paint' | 'wall', straightJoint?: number,
) {
    const backdrop = layer === 'wall';
    const finish = random(156);
    const frame = indFrame(design.tablet);
    const classic = design.style === 'dual' && (!design.tablet || design.tablet === 'princeStop');
    const irtGlass = isIrtGlass(design.tablet);
    const early = irtGlass || design.tablet === 'caravel' || design.tablet === 'panel' || design.tablet === 'broadway';
    const fieldTint = early ? .34 : classic || design.tablet === 'sheridan' ? .53
        : frame?.fieldFinish === 'matte' ? .19 : frame?.form === 'guide' ? .42 : frame?.finish ? .58 : 1;
    const captionTint = frame?.form === 'squares' && frame.finish === 'uniform' ? .19 : 1;
    const satin = classic || irtExit(design.tablet) || frame?.rimFinish === 'satin';
    const mix = classic ? 'dual' : isCanal(design.tablet) ? 'canal'
        : design.tablet === 'sheridan' || design.tablet === 'springVine' || isCanarsie(design.tablet) ? design.tablet : undefined;
    const irregularity = design.style === 'ind' || early ? .42 : design.style === 'dual' && (!isCanarsie(design.tablet) || design.tablet === 'interlocked') ? .69 : 1;
    const batch = !backdrop && mix ? mixedGlass(colors, mix) : undefined;
    // Distorting shared corners in world space keeps adjacent pieces together.
    const cut = (points: Polygon) => points.map(([x, y]): Point => [
        x + irregularity * (0.16 * noise(0.36 * x, 0.27 * y) + 0.078 * noise(2 * x, 1.4 * y)),
        // At a change of tile size the two courses have different
        // corners. Keep their shared edge straight so uneven cuts
        // cannot open gaps between the bricks and the wall squares.
        straightJoint !== undefined && Math.abs(y - straightJoint) < 1e-6 ? straightJoint
            : y + irregularity * (0.11 * noise(0.24 * x + 87, 0.41 * y) + 0.067 * noise(1.75 * x + 55, 1.3 * y)),
    ]);
    return (
        points: Polygon, material: Material, elevation = 0, face?: TileFace,
        wall?: { color: string; surface?: WallSurface },
    ) => {
        const color = wall?.color ?? batch?.(material) ?? colors[material];
        const shape = cut(points);
        const x = shape.reduce((sum, p) => sum + p[0], 0) / shape.length;
        const y = shape.reduce((sum, p) => sum + p[1], 0) / shape.length;
        // Wallpaper adds rows above the sign. Seed the wall by location so
        // existing wall tiles keep their glaze when the crop changes.
        const dice = backdrop ? random(Math.round(x * 8191 + y * 63533)) : finish;
        // Painted curves are made of several selectable strokes. Avoid
        // tinting each segment independently where two curves meet.
        const ink = layer === 'paint' && material === 'letter' && elevation > 0;
        // A single coat of paint spans many piers. Its texture comes
        // from the plaster beneath, without tile-by-tile tint changes.
        const satinRim = satin && material === 'outer';
        const cushioned = frame?.rimFinish === 'cushioned' && material === 'outer';
        const tint = ink || material === 'mortar' || plastered(wall?.surface) ? 0 : satinRim || wall?.surface === 'satin' ? .16 :
            wall?.surface === 'streaked' ? .31 : cushioned ? .44 : material === 'field' ? fieldTint : material === 'caption' ? captionTint :
            material === 'letter' || material === 'wall' || material === 'porcelain' ? .52 : 1;
        const shade = (dice() + dice() - 1) * 19 * tint;
        const hue = (dice() - 0.5) * 13 * tint;
        const hex = parseInt(color.slice(1), 16);
        const rgb: Tile['rgb'] = [(hex >> 16) + shade + hue, ((hex >> 8) & 255) + shade, (hex & 255) + shade - hue];
        const tile: Tile = { shape, material: backdrop ? 'wall' : material, x, y, rgb, elevation,
            // The same shading loop sees plaster, glass and porcelain.
            // Give all three the same property layout as they are made.
            wallSurface: wall?.surface, glass: undefined, paintEdge: undefined,
            tiltX: dice() - 0.5, tiltY: dice() - 0.5, gloss: dice() };
        // The polished field at Columbus Circle catches bright specks
        // even where the small stone pieces around it stay dull.
        if (irtGlass && !backdrop && material !== 'field' && material !== 'letter' && face && 'glass' in face) tile.gloss *= .19;
        // On the Steinway frame the reflected tubes vary slightly
        // across the border, even where they break up on the glass.
        if (satinRim) {
            tile.gloss = .33 + .42 * tile.gloss;
            tile.tiltY *= .6;
        }
        // On the border at 46 St, light catches a rolled edge even
        // where the glaze at the center of the square is in shadow.
        // https://commons.wikimedia.org/wiki/File:IND_Queens_Boulevard_46th_Street_Mosaic.jpg
        if (cushioned) {
            tile.ceramicJoint = .164 + .065 * tile.tiltX;
            tile.gloss = .27 + .52 * tile.gloss;
            tile.tiltY *= .72;
        }
        // The navy glass at Spring Street catches a pair of tubes
        // continuously across several pieces. The white strokes reflect
        // only a few patches, even when the whole row faces the light.
        if (material === 'field' && frame?.fieldFinish === 'smooth') {
            tile.gloss = .29 + .63 * tile.gloss;
            tile.tiltY *= .76;
        }
        // The fired squares have a continuous gloss even where the
        // vertical streaks make one face duller than the next.
        if (wall?.surface === 'streaked') tile.gloss = .36 + .52 * tile.gloss;
        tiles.push(tile);
        if (face) {
            if ('print' in face) fire(tiles, tile, face.print, colors.print);
            else if ('glass' in face) tile.glass = face.glass;
            else if ('ceramicJoint' in face) tile.ceramicJoint = face.ceramicJoint;
            else if ('troweled' in face) tile.troweled = true;
            else tile.cast = face.cast;
        }
        return tile;
    };
}

// Keep the marks immediately after their face so overlapping colors
// share its tilt and gloss. Foreground strokes keep individual brush
// IDs. Both halves of an arrow meet at the same irregular joint.
function fire(tiles: Tile[], tile: Tile, marks: Polygon[], color: string) {
    const wall = tile.material === 'wall';
    const dye = parseInt(color.slice(1), 16);
    const [a, b, c, d] = tile.shape;
    const onTile = ([u, v]: Point): Point => {
        const at = (i: number) => (1 - v) * (a[i] * (1 - u) + b[i] * u) + v * (d[i] * (1 - u) + c[i] * u);
        return [at(0), at(1)];
    };
    for (const mark of marks) {
        tiles.push({ ...tile, shape: mark.map(onTile), material: wall ? 'wall' : 'print',
            wallSurface: wall ? 'ink' : undefined, rgb: [dye >> 16, (dye >> 8) & 255, dye & 255] });
    }
}

// One unit is one ordinary Prince Street tessera. The IND grid is 15 rows
// per capital, so a common 16-unit cap height takes slightly larger pieces.
function nameTablet(design: Design, place: PlaceTile) {
    const { style } = design;
    const ind = style === 'ind';
    const early = style === 'irt';
    const pitch = ind ? indPitch : 1;
    const inset = ind ? 4 * pitch : early ? irtInset : 8;
    const first = nameLine(design.text, design);
    const second = design.line2 ? nameLine(design.line2, design) : undefined;
    const subtitle = second && design.layout === 'subtitle';
    const scale = subtitle ? 10 * pitch / 16 : 1;
    const run = Math.max(first.width, (second?.width ?? 0) * scale);
    const margin = ind ? 6 * pitch : early ? 4 : 3.3;
    const width = Math.ceil(Math.max(run + 2 * margin, 18) / pitch - 1e-8) * pitch;
    const padding = second ? (subtitle && !ind ? 5 : 3) * pitch : early ? 3 : 2 * pitch;
    const height = 16 + 2 * padding + (second ? 4 * pitch + 16 * scale : 0);
    if (ind) surround(width, height, 0, inset, inset, 'outer', place);
    else if (early) irtFrame(width, height, place);
    else dualFrame(width, height, place);

    const cut = random(42);
    for (let row = 0; row < Math.round(height / pitch); row++) {
        let x = 0;
        while (x < width - 1e-7) {
            const step = ind ? pitch : row % 2 === 0 && x === 0 ? 0.62 : 1.02 + (cut() - 0.5) * 0.22;
            const end = width - x - step < 0.46 ? width : x + step;
            place(rectangle(x, row * pitch, end - x, pitch), 'field');
            x = end;
        }
    }

    // If the IND lines differ by an odd number of squares, center to the
    // nearest course to avoid a half-tile offset at every stem.
    const center = (length: number) => ind
        ? Math.round((width - length) / (2 * pitch)) * pitch + length / 2
        : width / 2;
    placeLine(first, center(first.width), padding + 8, 1, place);
    if (second) {
        const cy = height - padding - 8 * scale;
        const space = (width - second.width * scale) / 2;
        if (subtitle && !ind && space >= 18) {
            for (const cx of [space / 2, width - space / 2]) {
                for (let u = -7; u < 7; u++) {
                    for (let v = -1; v < 1; v++) place(rectangle(cx + u, cy + v, 1, 1), 'trim');
                }
                diamond(cx, cy, place);
            }
        }
        placeLine(second, center(second.width * scale), cy, scale, place);
    }
    const glass = ind ? { pitch } : early ? undefined : { pitch, joints: { letter: .082, field: .103 } };
    return { width, height, inset, glass };
}

function placeTablet(design: Design, place: PlaceTile): TabletLayout {
    if (!design.tablet || design.tablet === 'princeStop') return nameTablet(design, place);
    if (isIrtGlass(design.tablet)) return irtGlassTablet(design.tablet, design, place);
    if (isHistoricTablet(design.tablet)) return historicTablet(design.tablet, design, place);
    if (design.tablet === 'sheridan') return sheridanTablet(design, place);
    if (isCanal(design.tablet)) return canalTablet(design.tablet, design, place);
    if (isCanarsie(design.tablet)) {
        return { ...canarsieTablet(design.tablet, design, place), captionGrid: { width: 7, height: 7 } };
    }
    return indTablet(design.tablet, design, place);
}

export function compose(design: Design, frame: ExportFrame = {}, includeWall = true): Mosaic {
    const { foreground, withWall } = prepareMosaic(design, frame);
    return includeWall ? withWall(wallCrop(foreground)) : foreground;
}

// The name and surrounding architecture determine the framing. Once
// the caller knows the pixel grid it can request just the visible wall
// and its lighting margin, without placing the foreground twice.
export function prepareMosaic(design: Design, frame: ExportFrame = {}) {
    const colors = colorsFor(design);
    const tiles: Tile[] = [];
    const place = placer(tiles, colors, design, paintFinish(design.tablet) ? 'paint' : 'tile');

    const tablet = placeTablet(design, place);
    const { width, height, inset } = tablet;
    // The tablet can have much coarser glass than the artwork below it.
    // Set the finish before appending those pieces or applying hand paint.
    if (tablet.glass) {
        const { pitch, variation, joints } = tablet.glass;
        const glass = (layer: 'field' | 'letter') =>
            glassTile(typeof pitch === 'number' ? pitch : pitch[layer], joints?.[layer]);
        const letters = glass('letter'), field = glass('field');
        const dice = random(285);
        for (const tile of tiles) {
            // Ely Avenue scatters a second glass color through the field.
            if (tile.material !== 'field' && tile.material !== 'letter' && tile.material !== 'accent') continue;
            tile.glass = tile.material === 'letter' ? letters : field;
            if (!variation || tile.material !== 'field') continue;
            const batch = noise(.081 * tile.x, .11 * tile.y);
            const shade = (94 * batch + 32 * (dice() + dice() - 1)) * variation;
            const [r, g, b] = tile.rgb;
            tile.rgb = [r + shade, g + shade, b + shade];
        }
    }
    const tabletCount = tiles.length;
    const strip = placeExtras(design, tablet, place);
    // Indices count only the foreground. Wider wallpaper crops prepend
    // more wall tiles, but the same stroke must still land on the same cut.
    for (const { tile, color } of design.paint ?? []) {
        const piece = tiles[tile];
        if (!piece || piece.material === 'mortar') continue;
        const hex = parseInt(color.slice(1), 16);
        piece.rgb = [hex >> 16, (hex >> 8) & 255, hex & 255];
    }
    const sign = { x: -inset, y: -inset, width: width + 2 * inset, height: height + 2 * inset };
    // The midpoint of a pair can be bare wall. Aim at the first name
    // before adding an exit strip or allowing for the surrounding wall.
    const primary = tablet.beds?.[0] ?? sign;
    const focus = { x: primary.x + primary.width / 2, y: primary.y + primary.height / 2 };
    const backing = (tablet.beds ?? [sign]).map(groutBed);
    if (strip) backing.push(groutBed(strip));
    const subject = {
        sign, bounds: bounds(tiles), text: design.text, line2: design.line2, badge: design.badge,
        caption: tablet.caption && { ...tablet.caption, field: colors.caption, ink: colors.print },
    };
    const pattern = stationWall(design, subject);
    const fixture = mountFixture(design, width / 2, pattern.tubeMask);
    const foreground: Mosaic = {
        overhangs: [], fixture, design, tiles, width, height, inset, bounds: subject.bounds, backing, frame,
        paintRanges: [{ start: 0, end: tiles.length, offset: 0 }],
        wallArea: pattern.area, wallTile: wallTile(pattern), horizon: pattern.horizon,
        platformArea: design.fullPlatform ? pattern.platform : undefined,
    };
    function withWall(crop: View): Mosaic {
        const overhangs: Overhang[] = [];
        const wall: Tile[] = [];
        const backdrop = placer(wall, colors, design, 'wall', pattern.upperBrick?.bottom);
        const fittings: Tile[] = [];
        function context(target: Tile[], place: ReturnType<typeof placer>): WallContext {
            return {
                ...subject, fixture, solid: !tablet.beds, area: pattern.area, crop,
                white: colors.wall, mortar: groutColor(design), customWall: design.colors?.wall,
                tile(shape, color, elevation, finish) {
                    const surface = typeof finish === 'object' ? finish.surface : finish;
                    const piece = place(shape, 'wall', elevation, undefined, { color, surface });
                    if (typeof finish === 'object') {
                        if ('grout' in finish) piece.grout = finish.grout;
                        else if ('glass' in finish) {
                            piece.glass = finish.glass;
                            // The upright frieze only catches a few points of
                            // light above the reflective white subway tile.
                            piece.gloss *= .32;
                        } else piece.paintEdge = finish.edge;
                    }
                },
                overhang(shape, color, elevation, shadow) {
                    const piece = place(shape, 'wall', elevation, undefined, { color, surface: 'plaster' });
                    overhangs.push({ shape: piece.shape, shadow });
                },
                fired(shape, color, layers, level) {
                    const face = place(shape, 'wall', level, undefined, { color });
                    for (const layer of layers) fire(target, face, layer.marks, layer.color);
                },
                stencil(shape, color, finish = 'multiply') {
                    place(shape, 'print', 0, undefined, { color }).stencil = finish;
                },
            };
        }
        layWall(pattern, design, context(wall, backdrop), backdrop);
        pattern.mount?.(context(fittings, placer(fittings, colors, design, 'wall')));
        const start = wall.length;
        if (!fittings.length || tabletCount === tiles.length) {
            const paintRanges = [{ start, end: start + tiles.length, offset: start }];
            return { ...foreground, tiles: wall.concat(tiles, fittings), paintRanges, overhangs };
        }
        const installed = wall.concat(tiles.slice(0, tabletCount), fittings, tiles.slice(tabletCount));
        const offset = start + fittings.length;
        const paintRanges = [
            { start, end: start + tabletCount, offset: start },
            { start: offset + tabletCount, end: offset + tiles.length, offset },
        ];
        return { ...foreground, tiles: installed, paintRanges, overhangs };
    }
    return { foreground, withWall, focus };
}
