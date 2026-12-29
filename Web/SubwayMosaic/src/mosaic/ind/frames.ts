import type { DowntownSetting } from './downtown.ts';

// A frame is the painted foreground. Its lettering, finish and exits
// must survive a wall change, including in an older shared link.
export type NameFace = 'tablet' | 'queens' | 'steinway' | 'eighth' | 'harlem' | 'midtown' | 'fourteenth' | 'concourse' | 'brick' | 'tightBrick' | 'unruled';
export type Spacing = NameFace | 'soldier' | 'lower';
export type PassageSetting = 'garden' | 'street' | 'church';
export type HighExit = 'paired' | 'cranberry' | 'hotel' | 'upper';
export type StairArrow = 'left' | 'right' | 'both' | 'compact';

export interface GlassField {
    alignment: 'center' | 'left' | 'right';
    extraColumn?: true;
    mixed?: true;
}

type Grid = GlassField & {
    rows: number;
    padding: number;
    capCenter?: number;
} & (
    | { surround?: 'soldier' }
    | { surround: 'brick'; columns: number }
);

// The blank columns between two names belong to the wall. The
// distance is part of the lettering, even on a transparent export.
export type CaptionArrangement = 'spaced' | 'framed' | { gap: number };

export type ExitPlacement = 'rightOnTie' | 'towardArrow';

export type Frame = {
    title: string;
    finish?: 'polished' | 'fine' | 'uniform' | 'convex';
    fieldFinish?: 'matte' | 'smooth';
    rimFinish?: 'satin' | 'cushioned';
    captionColors?: { field: string; ink: string };
    captionFace?: 'eighth' | 'chelsea' | 'museum' | 'penn' | 'crosstown' | 'street' | 'canal' | 'chambers' | 'hudson' | 'nassau' | 'fulton' | 'highStreet' | 'jay' | 'jayRebuilt';
    exit?: 'double' | 'spaced' | 'smallC' | 'glass' | 'long' | 'low';
} & (
    | {
        form: 'name'; face: NameFace; spacing?: Spacing; grid: Grid;
        paired?: 'avenue'; exitPlacement?: ExitPlacement;
    }
    | { form: 'downtown'; setting: DowntownSetting }
    | { form: 'crosstown'; setting: 'north' | 'broadway' | 'south' | 'metropolitan' }
    | { form: 'penn'; border: 'double' | 'single' }
    | { form: 'lower'; face: 'eighth'; spacing: 'lower'; stacked: boolean }
    | { form: 'squares'; arrangement?: CaptionArrangement }
    | { form: 'band'; row: 0 | 1 | 2 }
    | { form: 'passage'; setting: PassageSetting; arrow: 'left' | 'right' }
    | { form: 'guide'; arrow: 'left' | 'right' }
    | { form: 'stair'; arrow: StairArrow }
    | { form: 'transfer'; setting: 'below' | 'street' | 'inline' | 'steinway' | 'underpass'; arrow: 'left' | 'right' }
    | { form: 'transfer'; setting: 'highExit'; variant: HighExit; arrow: 'left' | 'right' }
    | { form: 'museum' | 'marker' | 'ribbon' | 'newtown' }
);

const standard = { form: 'name', face: 'tablet', grid: { rows: 19, padding: 10, alignment: 'center' } } as const;
const queens = {
    ...standard, captionFace: 'street', finish: 'uniform', captionColors: { field: '#161515', ink: '#ece6d9' },
} as const;
const polished = { finish: 'polished', captionFace: 'eighth' } as const;
const eighth = { ...polished, form: 'name', face: 'eighth', grid: { rows: 19, padding: 12, alignment: 'left' } } as const;
const crosstown = { form: 'crosstown', finish: 'fine', captionFace: 'crosstown' } as const;
const midtown = {
    ...eighth, face: 'midtown', exit: 'double',
    grid: { ...eighth.grid, alignment: 'right', extraColumn: true },
} as const;
const replacement = {
    form: 'downtown', fieldFinish: 'matte', finish: 'uniform', rimFinish: 'satin', captionFace: 'crosstown',
} as const;
const penn = { form: 'penn', finish: 'convex', captionFace: 'eighth' } as const;
const passage = { form: 'passage', finish: 'convex', captionFace: 'eighth' } as const;
const highExit = { form: 'transfer', setting: 'highExit', variant: 'paired', finish: 'fine', fieldFinish: 'smooth' } as const;
const brick = {
    form: 'name', finish: 'uniform', exit: 'smallC', captionFace: 'street',
    captionColors: { field: '#090b0c', ink: '#e3e8e4' },
} as const;
const lower = { ...polished, form: 'lower', face: 'eighth', spacing: 'lower' } as const;

// The keys are serialized in links. Keep labels and rendering choices
// together so an added frame is also available to the editor.
const frames = {
    indName: { ...standard, title: 'Name tablet' },
    indQueens: {
        ...queens, title: 'Queens Boulevard', face: 'queens', rimFinish: 'cushioned', exitPlacement: 'rightOnTie',
        grid: { ...standard.grid, alignment: 'left' },
    },
    indSteinway: {
        ...queens, title: 'Steinway Street', face: 'steinway', rimFinish: 'satin', exitPlacement: 'towardArrow',
        grid: { ...standard.grid, padding: 12, alignment: 'left', extraColumn: true },
    },
    indNewtown: {
        title: 'Grand Av · Newtown', form: 'newtown', exit: 'spaced', captionFace: 'street',
        finish: 'polished', rimFinish: 'satin', captionColors: { field: '#0e0c10', ink: '#e7e0d9' },
    },
    indEighth: { ...eighth, title: 'Eighth Avenue', paired: 'avenue' },
    indLower: { ...lower, title: 'Lower level, paired exits', stacked: false },
    indLowerStack: { ...lower, title: 'Lower level, stacked exits', stacked: true },
    indMidtown: { ...midtown, title: 'Midtown' },
    indChelsea: {
        ...midtown, title: '23 St · Gold glass', captionFace: 'chelsea',
        captionColors: { field: '#0d0d16', ink: '#e7e9ef' },
    },
    indFourteenth: {
        ...eighth, title: '14 St replacement', face: 'fourteenth',
        grid: { rows: 20, padding: 20, alignment: 'right', extraColumn: true, capCenter: 9.5 },
    },
    indSpring: {
        title: 'Spring St · South end', form: 'downtown', setting: 'spring',
        fieldFinish: 'smooth', finish: 'polished', rimFinish: 'satin', captionFace: 'crosstown',
    },
    indSpringNorth: { ...replacement, title: 'Spring St · North end', setting: 'prince' },
    indSpringAngled: { ...replacement, title: 'Spring St · Angled R', setting: 'charlton' },
    indCanal: { ...replacement, title: 'Canal St · Blue frame', setting: 'canal', fieldFinish: 'smooth' },
    indCanalTrack: {
        title: 'Canal St · Black frame', form: 'downtown', setting: 'express', captionFace: 'crosstown',
        fieldFinish: 'smooth', finish: 'polished',
    },
    indPenn: { ...penn, title: 'Penn Station', border: 'double' },
    indPennEarly: { ...penn, title: 'Penn Station, single border', border: 'single' },
    indGardenLeft: { ...passage, title: 'Garden arrow left', setting: 'garden', arrow: 'left' },
    indGardenRight: { ...passage, title: 'Garden arrow right', setting: 'garden', arrow: 'right' },
    indChurchLeft: { ...passage, finish: 'fine', title: 'St Pauls Church arrow left', setting: 'church', arrow: 'left' },
    indChurchRight: { ...passage, finish: 'fine', title: 'St Pauls Church arrow right', setting: 'church', arrow: 'right' },
    indPennLeft: { ...passage, title: '33 St arrow left', setting: 'street', arrow: 'left' },
    indPennRight: { ...passage, title: '33 St arrow right', setting: 'street', arrow: 'right' },
    indHarlem: { ...eighth, title: 'Harlem wide spacing', face: 'harlem' },
    indGreenpoint: { ...crosstown, title: 'Crosstown, northern section', setting: 'north' },
    indMetropolitan: { ...crosstown, title: 'Metropolitan Avenue', setting: 'metropolitan', exit: 'long' },
    indBroadway: { ...crosstown, title: 'Broadway, wide margins', setting: 'broadway' },
    indCrosstown: { ...crosstown, title: 'Crosstown, southern section', setting: 'south' },
    indCrosstownLow: { ...crosstown, title: 'Crosstown, low exit', setting: 'south', exit: 'low' },
    indConcourse: { ...standard, title: 'Concourse Line', face: 'concourse' },
    indMuseum: { title: 'Museum, tile exit', form: 'museum', captionFace: 'museum' },
    indMuseumGlass: { title: 'Museum, glass exit', form: 'museum', exit: 'glass' },
    indSoldier: {
        title: 'White tile surround', form: 'name', face: 'concourse', spacing: 'soldier', finish: 'uniform', exit: 'smallC',
        grid: { ...standard.grid, rows: 21, surround: 'soldier' },
    },
    indBrick: {
        ...brick, title: 'White surround, square corners', face: 'brick', spacing: 'soldier',
        grid: { rows: 20, padding: 10, alignment: 'left', surround: 'brick', columns: 90 },
    },
    indTightBrick: {
        ...brick, title: 'White surround, close spacing', face: 'tightBrick',
        grid: { rows: 20, padding: 19, alignment: 'right', surround: 'brick', columns: 88 },
    },
    indMixed: { ...standard, title: 'Mixed glass', grid: { ...standard.grid, mixed: true } },
    indUnruled: { ...standard, title: 'Suffix without rule', face: 'unruled' },
    indOpen: { ...standard, title: 'Spaced exit words', exit: 'spaced' },
    indCaption: { title: 'Tile caption', form: 'squares' },
    indCanalCaption: { title: 'Canal St · Small capitals', form: 'squares', captionFace: 'canal' },
    indChambers: { title: 'Chambers St · Block capitals', form: 'squares', captionFace: 'chambers' },
    indHudson: { title: 'Hudson Terminal · Small AND', form: 'squares', captionFace: 'hudson' },
    indBroadwayEnd: {
        title: 'BWAY · 15-tile gap', form: 'squares', captionFace: 'nassau', arrangement: { gap: 15 },
    },
    indBroadwayNassau: {
        title: 'BWAY · 16-tile gap', form: 'squares', captionFace: 'nassau', arrangement: { gap: 16 },
    },
    indFulton: {
        title: 'Fulton St · Flared T', form: 'squares', finish: 'uniform', captionFace: 'fulton', arrangement: { gap: 1 },
    },
    indJay: { title: 'Jay St · Low hook', form: 'squares', finish: 'uniform', captionFace: 'jay' },
    indJayRebuilt: { title: 'Jay St · Short hook', form: 'squares', finish: 'uniform', captionFace: 'jayRebuilt' },
    indHighStreet: { title: 'High St · Short bar on G', form: 'squares', finish: 'uniform', captionFace: 'highStreet' },
    indCrosstownCaption: { title: 'Crosstown caption', form: 'squares', captionFace: 'crosstown' },
    indNumber: { title: 'Eighth Avenue numerals', form: 'squares', captionFace: 'eighth' },
    indPennNumber: { title: 'Penn Station numerals', form: 'squares', captionFace: 'penn' },
    indMuseumNumber: { title: 'Museum numerals', form: 'squares', captionFace: 'museum' },
    indInlay: { title: 'Inlaid band', form: 'band', row: 1 },
    indHigh: { title: 'Raised inlay', form: 'band', row: 2 },
    indLow: { title: 'Lowered inlay', form: 'band', row: 0 },
    indMarker: { title: 'Trackside plaque', form: 'marker' },
    indRibbon: { title: 'Mixed-case ribbon', form: 'ribbon' },
    indFramed: { title: 'Framed caption', form: 'squares', arrangement: 'framed' },
    indSpaced: { title: 'Spaced caption', form: 'squares', arrangement: 'spaced' },
    indStairLeft: { title: 'Stairway arrow left', form: 'stair', arrow: 'left' },
    indStairRight: { title: 'Stairway arrow right', form: 'stair', arrow: 'right' },
    indStairBoth: { title: 'Stairway double arrow', form: 'stair', arrow: 'both' },
    indStairShort: { title: 'Compact double arrow', form: 'stair', arrow: 'compact' },
    indHighExitLeft: { ...highExit, title: 'High St · Left exit first', arrow: 'left' },
    indHighExitRight: { ...highExit, title: 'High St · Right exit first', arrow: 'right' },
    indCranberryExit: { ...highExit, title: 'Fulton St · Narrow left arrow', variant: 'cranberry', arrow: 'left' },
    indAdamsExit: { ...highExit, title: 'Adams St · Upper landing', variant: 'upper', arrow: 'right' },
    indHotelExit: { ...highExit, title: 'Fulton St · Notched right arrow', variant: 'hotel', arrow: 'right' },
    indUnderpassLeft: { title: 'Underpass arrow left', form: 'transfer', setting: 'underpass', arrow: 'left', finish: 'fine' },
    indUnderpassRight: { title: 'Underpass arrow right', form: 'transfer', setting: 'underpass', arrow: 'right', finish: 'fine' },
    indTransferLeft: { title: 'Mezzanine arrow left', form: 'transfer', setting: 'below', arrow: 'left' },
    indTransferRight: { title: 'Mezzanine arrow right', form: 'transfer', setting: 'below', arrow: 'right' },
    indSteinwayLeft: { title: 'Steinway arrow left', form: 'transfer', setting: 'steinway', arrow: 'left' },
    indSteinwayRight: { title: 'Steinway arrow right', form: 'transfer', setting: 'steinway', arrow: 'right' },
    indStreetLeft: { title: 'Street exit left', form: 'transfer', setting: 'street', arrow: 'left' },
    indStreetRight: { title: 'Street exit right', form: 'transfer', setting: 'street', arrow: 'right' },
    indInlineLeft: { title: 'Inline arrow left', form: 'transfer', setting: 'inline', arrow: 'left' },
    indInlineRight: { title: 'Inline arrow right', form: 'transfer', setting: 'inline', arrow: 'right' },
    indGuideLeft: { title: 'Concourse arrow left', form: 'guide', arrow: 'left' },
    indGuideRight: { title: 'Concourse arrow right', form: 'guide', arrow: 'right' },
} as const satisfies Record<string, Frame>;

export type IndTablet = keyof typeof frames;
export const indTablets = Object.fromEntries(
    Object.entries(frames).map(([key, frame]) => [key, 'IND · ' + frame.title]),
) as Record<IndTablet, string>;

// BWAY and NASSAU split one station name across two captions.
// Each exit at High Street points to a different destination.
export function independentExits(frame?: Frame) {
    return frame?.form === 'transfer' && frame.setting === 'highExit';
}

export function pairedCaptions(frame?: Frame) {
    return independentExits(frame) || frame?.form === 'squares' && typeof frame.arrangement === 'object';
}

export function hasRim(frame?: Frame) {
    return frame?.form === 'penn' && frame.border === 'double' || frame?.form === 'passage' && frame.setting === 'garden';
}

export function isIndTablet(id?: string): id is IndTablet {
    return !!id && Object.hasOwn(frames, id);
}

export function indFrame(id: IndTablet): Frame;
export function indFrame(id?: string): Frame | undefined;
export function indFrame(id?: string): Frame | undefined {
    return isIndTablet(id) ? frames[id] : undefined;
}
