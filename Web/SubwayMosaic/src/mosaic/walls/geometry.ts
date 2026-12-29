import { rectangle, type Glass, type Point, type Polygon } from '../../rendering/geometry.ts';
import type { CaptionLine } from '../caption.ts';
import type { Tile, View } from '../layout.ts';

// All cuts share the tablet's coordinate system. The wall can extend beyond
// the visible crop, but moving that crop must never shift the tile courses.
export type WallSurface =
    | 'faience' | 'smalti' | 'granite' | 'paving' | 'curb' | 'bronze' | 'cement' | 'steel'
    | 'plaster' | 'limewash' | 'ink' | 'glazed' | 'track' | 'satin' | 'streaked'
    | 'wood' | 'matteWood' | 'scuffedWood' | 'varnishedWood' | 'uprightWood' | 'rubbedWood' | 'flakedWood' | 'oak';

// Maximum distance, in drawing units, that the ceramic shader
// samples the relief map on either side of the current pixel.
export const reliefReach = .4;

// Two courses of different widths have independent corners. Carry
// the lower edge of the backing under the next material by the full
// vertical variation of a hand-cut joint in layout.ts.
export const jointOverlap = .18;

// Pieces in these reliefs model changes of depth in a continuous surface.
// Both the paint pass and SVG omit grout between adjacent pieces.
export function continuousFinish(tile: Tile) {
    const surface = tile.wallSurface;
    if (tile.cast === 'faience' || surface === 'faience') return 'faience';
    if (surface === 'cement' || surface === 'steel' || surface === 'bronze') return surface;
    if (plastered(surface)) return 'plaster';
    if (wooden(surface)) return 'wood';
}

export function plastered(surface: WallSurface | undefined) {
    return surface === 'plaster' || surface === 'limewash';
}

export function wooden(surface: WallSurface | undefined) {
    return surface === 'wood' || surface === 'matteWood' || surface === 'scuffedWood' || surface === 'varnishedWood'
        || surface === 'uprightWood' || surface === 'rubbedWood' || surface === 'flakedWood' || surface === 'oak';
}

// Replacement tile can have fresh mortar next to the original,
// blackened joints. Keep that distinction on the installed piece.
// Newly installed porcelain can have much paler grout than the
// older name beside it. Otherwise use the editor's grout choice.
export type WallFinish<T extends WallSurface = WallSurface> = T | {
    surface: T;
    grout: readonly [number, number, number];
};

// The joins between these broad, flat sections are construction
// cuts in a single coat of paint. Narrow trim and curved reveals
// still have distinct edges.
export type PaintCoat = { surface: 'plaster' | 'limewash'; edge: 'panel' | 'curve' };
export const paintedWall = { surface: 'plaster', edge: 'panel' } as const;
export const limewashed = { surface: 'limewash', edge: 'panel' } as const;

export type WallTile = (
    shape: Polygon, color: string, elevation?: number,
    finish?: WallFinish | PaintCoat | { surface: 'smalti'; glass: Glass },
) => void;

// Stencils multiply the color of the tile under them. This channel
// value leaves it unchanged. Wear fades the pigment between flecks.
export const clearPigment = 226;
export const stencilWear = .45;

export const smaltiPitch = .55;

// The smaller inscriptions in passages are shown closer than the
// platform signs. Match the cuts to their wall course at either scale.
export const indSquare = 5.8;
export const brickCourse = .7 * indSquare;
export const passagePitch = 9;

// The thick mortar around each white brick continues through the
// upright tiles of the frame. Both use the full width in wall units.
export const concourseBrick = { ceramicJoint: .056 * indSquare };

// A patch of diffuse light falling on a wall, measured from the
// tablet center in courses. Color is incident light in linear RGB.
export interface LightPool {
    x: number; y: number;
    spreadX: number; spreadY: number;
    color: readonly [number, number, number];
}

export interface WallLighting {
    ambient: number;
    key: LightPool;
    fill: LightPool;
    bounce?: LightPool;
    // A low beam can shade the upper half of the same tablet.
    // Measure the center and half-width of the penumbra in courses.
    shade?: { y: number; radius: number; transmission: LightPool['color'] };
}

// On glazed color bands, only part of the opposite platform's
// light is visible. The center and spread are in wall squares
// relative to the middle of the sign. Height comes from the tube.
export interface BandLight {
    target: 'band';
    center: number;
    spread: number;
    slope: number;
}

// A row of lamps on the opposite platform may reflect in the
// inscription as well as in the larger tiles beside it. Measure the
// row down from the frame top and its run from the tablet center.
export interface PlatformStrip {
    course: number;
    power: number;
    slope?: number;
    // A narrow panel can reflect alongside a much taller diffuser.
    // The scale applies to the height of its image on each material.
    heightScale?: number;
    // Two groups of lamps can leave a dark gap over the name.
    span?: { center: number; radius: number; separation?: number };
}

// Lamps running across the platform appear end-on in the porcelain.
// Measure the center of each end from the middle of the tablet top.
// Separation is the projected gap between tube axes at the upper end.
export interface TubePair {
    top: Readonly<Point>;
    bottom: Readonly<Point>;
    separation: number;
    power: number;
}

type PlatformRow = PlatformStrip & { pairs?: readonly TubePair[] };

export interface Spot {
    center: number;
    course: number;
    spreadX: number;
    spreadY: number;
    power: number;
    shape?: 'round' | 'strip';
}

export type StripLighting = {
    spot?: never;
    // Focused lamp reflections on the glass can fall outside a
    // broad strip. Each takes its own position and spread in courses.
    glassSpots?: readonly Spot[];
    polishedLetters?: boolean;
    main: PlatformRow;
    // A second lamp shares the first one's tint. An opaque panel
    // reflected beside it has its own linear RGB image instead.
    second?: PlatformStrip & { panelColor?: LightPool['color'] };
} & (
    // A diffuser covers several wall courses. On a convex piece of
    // glass we can measure the gap between two exposed tubes instead.
    | { diffuserHeight: number; nearTubeSeparation?: never }
    | { diffuserHeight?: never; nearTubeSeparation?: number }
);

// Broad sheets of pressed tile show separate images on the face
// and on the rounded edges at the joints. A train across the track
// can add a second color, measured from the right of the name.
export interface TailLight {
    tail: Readonly<Point>;
    slope: number;
    power: number;
    interval: number;
    from: number;
}

export type CabLights = TailLight | {
    route: Readonly<Point>;
    tail: Readonly<Point>;
    post: Readonly<Point>;
};

export interface RolledLighting {
    rolled: PlatformStrip;
    second?: (PlatformStrip & { panelColor?: never }) | {
        panelColor: LightPool['color'];
        cab: CabLights;
    };
}

export type PlatformLight = {
    target: 'platform';
    // Linear RGB, independent of the room light.
    tint?: LightPool['color'];
} & (StripLighting | RolledLighting | {
    spot: Spot;
    // A separate lamp can reflect in the surrounding porcelain
    // while the glass catches the spot.
    porcelain?: PlatformRow;
    second?: never;
});

// Physical lights that can enter the crop. Distances use the same
// coordinates as the tiles, relative to the center of the top edge.
export interface TubeRail {
    height: number;
    period: number;
    gap: number;
    radius: number;
    offset?: number;
    separation?: number;
}

// A pair of columns can interrupt the rail on either side of the
// name. Measure both spans from the center of the inscription.
interface TubeMask {
    inner: number;
    outer: number;
}

export type MountedFixture = TubeRail & { center: number; mask?: TubeMask };

// Count from the nearer end of the name. After an edit, a turn or
// caption before the first letter stays put and one after the last follows it.
export type Column = { before: number } | { after: number };

export function column(at: Column, width: number) {
    return 'before' in at ? -at.before : width + at.after;
}

export type UpperBond = 'upright' | 'running';

export interface Wall {
    area: View;
    platform?: View;
    horizon?: number;
    tubeMask?: TubeMask;
    pitch: number;
    grid: 'square' | 'halfRow' | 'halfColumn' | 'brick' | 'longBrick' | 'concourseBrick' | 'upright' | 'uprightBrick';
    upperBrick?: { bond: UpperBond; bottom: number; course: number };
    // Replaced tiles occupy the original grid and share its joints.
    replacement?: (column: number, row: number) => { color: string; surface: WallFinish } | undefined;
    // Wall tiles and their fittings can follow a curved tunnel face.
    // The floor, platform and rails still have their own perspective.
    tiledFace?: (context: WallContext) => WallContext;
    draw?: (context: WallContext, face: WallContext) => void;
    // Install a layer over the name but behind added directions
    // and artwork. Leave it out of a transparent export.
    mount?: (context: WallContext) => void;
}

// Chambers' caption starts halfway across the white tile above it.
// The name and the purple stripe each keep their own vertical joints.
// https://commons.wikimedia.org/wiki/File:R179_C_Train_011.jpg
export function columnOrigin(x: number, { pitch, grid }: Pick<Wall, 'grid' | 'pitch'>) {
    return grid === 'halfColumn' ? x - pitch / 2 : x;
}

// On the Concourse Line the pitch follows the square tiles in the band.
// The staggered bricks below are shorter, even beside a full-height caption.
export function wallTile({ grid, pitch }: Pick<Wall, 'grid' | 'pitch'>) {
    switch (grid) {
        case 'square': case 'halfRow': case 'halfColumn': return { width: pitch, height: pitch };
        case 'brick': return { width: 2 * pitch, height: pitch };
        case 'longBrick': return { width: 2 * pitch, height: .6 * pitch };
        // At 170 St nineteen squares in the band line up with
        // ten white bricks below it, two courses above the name.
        case 'concourseBrick': return { width: 1.9 * pitch, height: .6 * pitch };
        case 'upright': return { width: pitch, height: 1.5 * pitch };
        case 'uprightBrick': return { width: pitch, height: 2 * pitch };
    }
}

export interface WallSubject {
    sign: View;
    bounds: View;
    text: string;
    line2?: string;
    badge?: string;
    // A second copy needs room before we choose the wall crop.
    caption?: CaptionLine & { field: string; ink: string };
}

// A soffit cuts off the light from above. A rail stands clear
// of the tiles, leaving a band of shadow lower down the wall.
// A projecting ledge casts a soft shadow directly below its edge.
// An upright can cast to either side of the light.
export type Shadow =
    | { kind: 'soffit'; reach: number }
    | { kind: 'rail'; drop: number; penumbra?: number }
    | { kind: 'upright'; reach: number; side?: 'left' | 'right' }
    | { kind: 'ledge'; reach: number; floor?: number; light?: 'diffuse' };

export interface Overhang {
    shape: Polygon;
    shadow: Shadow;
}

// Pigment tints the glaze underneath. A deposit has its own
// color and opacity. Use mount to carry it over the name.
export type Stencil = 'multiply' | { deposit: number };

export interface WallContext extends WallSubject {
    fixture?: MountedFixture;
    solid: boolean;
    area: View;
    crop: View;
    tile: WallTile;
    // Use the final edge of the mounted piece to cast its shadow.
    overhang: (shape: Polygon, color: string, elevation: number, shadow: Shadow) => void;
    // Each color uses the same normalized coordinates on the face.
    fired: (shape: Polygon, color: string, layers: { marks: Polygon[]; color: string }[], elevation?: number) => void;
    // Painted remnants continue over grout without a bevel of their own.
    stencil: (shape: Polygon, color: string, finish?: Stencil) => void;
    white: string;
    mortar: string;
    // A swatch replaces every era of white tile, even when the
    // station photograph gives the new panels their own glaze.
    customWall?: string;
}

// Anchor the repeats to a fixed point on the wall, with space
// for a name between the two halves of an interrupted band.
export function friezePanels(crop: View, start: number, width: number, opening = 0) {
    const right = crop.x + crop.width;
    const panels: { left: number; index: number }[] = [];
    const first = Math.floor((crop.x - start - opening) / width);
    for (let index = first; start + index * width < right; index++) {
        const left = start + index * width + (index < 0 ? 0 : opening);
        if (left + width > crop.x && left < right) panels.push({ left, index });
    }
    return panels;
}

// Lay all beds before the first glass. A long bed edge cuts across
// the small irregular pieces at the end of the neighboring panel.
export function glassPanels(context: WallContext, { x, y, width, height }: View, opening = 0) {
    const panels = friezePanels(context.crop, x, width, opening);
    for (const { left } of panels) glassBed(context, left, y, width, height);
    return panels;
}

// The hand-cut pieces in neighboring rows of a frieze have different
// lengths. A narrow gap between them should expose the grout beneath
// the glass, even when the rest of the wall is white porcelain.
export function glassBed({ tile, mortar }: WallContext, left: number, top: number, width: number, height: number) {
    tile(rectangle(left, top + jointOverlap, width, height - 2 * jointOverlap), mortar, -.1, 'cement');
}

export function diamond(tile: WallTile, x: number, y: number, r: number, color: string) {
    tile([[x, y - r], [x + r, y], [x, y + r], [x - r, y]], color);
}

export function disc(x: number, y: number, r: number) {
    const steps = r > 5 ? 40 : 10;
    return Array.from({ length: steps }, (_, i): Point =>
        [x + r * Math.cos(2 * Math.PI * i / steps), y + r * Math.sin(2 * Math.PI * i / steps)]);
}
