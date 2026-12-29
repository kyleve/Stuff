import type { ExitTiles } from './ind/exit-tiles.ts';
import { indFrame, indTablets, isIndTablet } from './ind/frames.ts';
import { backgrounds, wallInfo, type Background, type WallInfo } from './walls/catalog.ts';
import type { Material } from '../rendering/geometry.ts';

export const mosaicLooks = { illustration: 'Illustration', realistic: 'Realistic' };
export type MosaicLook = keyof typeof mosaicLooks;
export type Style = 'irt' | 'dual' | 'ind';
export type Palette = Record<Material, string> & { name: string };
export const panelName = '72 ST';
export const historicTablets = {
    panel: '72 St · Historic panel',
    broadway: '72 St · Lettering adaptation',
    astor: 'Astor Place',
    bleecker: 'Bleecker Street',
    union: 'Union Square',
    city: 'Old City Hall',
    stepped: '28 St · Stepped faience',
    mott: 'Mott Avenue · Mosaic',
    inlaidArrow: 'Inlaid arrow · Sans serif',
    inlaidSerif: 'Inlaid arrow · Serif',
    serifEnamel: 'Platform · Serif enamel',
    enamel: 'Platform · Narrow enamel',
    pillar: 'Pillar · Stacked enamel',
    stencil: 'Pier · Stenciled number',
    painted: 'Pier · Painted number',
    caravel: 'Columbus Circle · Faience',
    viaduct: '125 St · Enamel board',
};
export type HistoricTablet = keyof typeof historicTablets;
const irtGlassTablets = {
    columbiaVine: 'Columbia · Book and lamp',
    columbusVine: 'Columbus Circle · Rosettes',
    wallVine: 'Wall St · Gold diamonds',
    springVine: 'Spring St · Rosettes',
    springTile: 'Spring St · Blue tile',
};
export type IrtGlass = keyof typeof irtGlassTablets;

export function isIrtGlass(id?: string): id is IrtGlass {
    return !!id && Object.hasOwn(irtGlassTablets, id);
}

const canarsieTablets = {
    canarsie: 'Canarsie · Mixed glass',
    interlocked: 'Canarsie · Close-set AVE',
    openWords: 'Canarsie · Open spacing',
    arrowLeft: 'Canarsie · Arrow left',
    arrowRight: 'Canarsie · Arrow right',
    mosaicPier: 'Canarsie · Pillar',
    trackside: 'Canarsie · Trackside panel',
    lozenges: 'Canarsie · Diamond panel',
    ribbon: 'Canarsie · Continuous frieze',
};
export type CanarsieTablet = keyof typeof canarsieTablets;
const canalTablets = {
    canal: 'Canal St · Stepped panels',
    canalBraid: 'Canal St · Braided panels',
};
export type CanalTablet = keyof typeof canalTablets;
export const tablets = {
    ...historicTablets, ...irtGlassTablets,
    princeStop: 'Prince St · Small wedge', sheridan: 'Christopher St · Two-tone glass',
    ...canalTablets, ...canarsieTablets, ...indTablets,
};
export type Tablet = keyof typeof tablets;

export function isHistoricTablet(id?: Tablet): id is HistoricTablet {
    return !!id && Object.hasOwn(historicTablets, id);
}

export function irtExit(id?: Tablet) {
    return id === 'springTile' || id === 'columbiaVine';
}

export function isCanal(id?: Tablet): id is CanalTablet {
    return !!id && Object.hasOwn(canalTablets, id);
}

export function isCanarsie(id?: Tablet): id is CanarsieTablet {
    return !!id && Object.hasOwn(canarsieTablets, id);
}

export function canarsieArrow(id?: Tablet) {
    return id === 'arrowLeft' || id === 'arrowRight';
}

export function trackPanelFrame(frame?: Tablet) {
    return frame === 'trackside' || frame === 'ribbon' || frame === 'lozenges';
}

export function printed(id?: Tablet) {
    const form = indFrame(id)?.form;
    return form === 'squares' || form === 'marker' || form === 'ribbon';
}

export function borderless(id?: Tablet) {
    const form = indFrame(id)?.form;
    return form === 'squares' || form === 'guide' || form === 'stair' || form === 'transfer'
        || form === 'lower' || form === 'marker' || form === 'ribbon';
}

export function tabletStyle(id: Tablet): Style {
    if (isHistoricTablet(id) || isIrtGlass(id)) return 'irt';
    if (id === 'princeStop' || isCanal(id) || id === 'sheridan' || isCanarsie(id)) return 'dual';
    if (isIndTablet(id)) return 'ind';
    return id satisfies never;
}

// Letters share a finish with the surface beneath them on these signs.
export function paintFinish(tablet?: Tablet) {
    switch (tablet) {
        case 'serifEnamel': case 'enamel': case 'pillar': return 'enamel';
        case 'painted': case 'stencil': return tablet;
        default: return undefined;
    }
}

export const motifs = {
    beaver: 'Beaver',
    stockade: 'Stockade',
    monarch: 'Monarch',
    whale: 'Whale',
    flower: 'Flower',
    bridge: 'Bridge',
    monogram: 'Initials',
} as const;
export type Motif = keyof typeof motifs;
export const tileColors = {
    field: 'Field', letter: 'Letters', outer: 'Border', rim: 'Rim',
    trim: 'Trim', accent: 'Accent', wall: 'Wall',
};
export type TileColor = keyof typeof tileColors;
export const arrows = { left: '← Left', right: '→ Right', both: '↔ Both', none: 'No arrow' };
export interface Direction {
    text: string;
    arrow: keyof typeof arrows;
}

// Leave space in the shared URL for both station lines and directions.
export const maxPaint = 96;

export interface Design {
    view?: 'model';
    text: string;
    style: Style;
    tablet?: Tablet;
    background?: Background;
    fullPlatform?: true;
    badge?: string;
    ordinals?: true;
    palette: number;
    wear: number;
    look?: MosaicLook;
    line2?: string;
    layout?: 'equal' | 'subtitle';
    directions?: Direction[];
    exitTiles?: ExitTiles['id'];
    motif?: Motif;
    colors?: Partial<Record<TileColor, string>>;
    grout?: string;
    gloss?: number;
    light?: number;
    overhead?: number;
    paint?: { tile: number; color: string }[];
}

export const finishKeys = ['gloss', 'light', 'overhead'] as const;

// Until the user chooses a look, keep each example's original treatment.
// Some walls model a reflection without a pool of light, or vice versa.
// An isolated tablet has no wall to suggest a look. The editor pins
// the visible choice before export so a transparent PNG keeps it.
export function mosaicLook(design: Design, wall: WallInfo | null = wallInfo(design)): MosaicLook {
    if (design.look) return design.look;
    if (!wall) return 'illustration';
    if (wall.defaultLook) return wall.defaultLook;
    return wall.illumination || wall.reflection || wall.blur || wall.tubeHeight === false ? 'realistic' : 'illustration';
}

export function overheadLevel({ overhead }: Design) {
    return overhead ?? .10;
}

const enamel = {
    umber: '#865331', ochre: '#c09257', porcelain: '#edeae2',
    ink: '#191713', mortar: '#908473', caption: '#191713', print: '#f3eee1', ivory: '#fff1cd', orange: '#ee8321', gold: '#edb33d',
    ocean: '#2c5982', sky: '#83bbca', leaf: '#42744c', coral: '#cc513c', slate: '#645f6a', yellow: '#f9d949',
};

function palette(
    name: string,
    field: string,
    outer: string,
    rim: string,
    trim: string,
    accent: string,
    letter = '#f3ead4',
): Palette {
    return { ...enamel, name, wall: '#e5e3da', field, outer, rim, trim, accent, letter };
}

function band(name: string, border: string, field = '#15171c'): Palette {
    return { ...palette(name, field, border, border, border, border, '#f1f0e9'), wall: '#e1e0dc' };
}

// These are interpretations of period materials. Keep colors fixed across
// operating systems and avoid depending on the display's CSS color scheme.
export const styles = {
    irt: {
        title: 'Early IRT',
        year: '1904',
        palettes: [
            palette('Evergreen', '#143d35', '#c88363', '#d7b276', '#4d7369', '#e0a64a'),
            palette('Lapis', '#152543', '#d9bc82', '#788c7a', '#395c7d', '#ce913b'),
            palette('Russet', '#6b2b21', '#cba97c', '#a55d45', '#514339', '#e0ac52'),
            palette('Teal', '#164958', '#d1bca0', '#74a39b', '#285463', '#d68e4b'),
            palette('Plum', '#462c41', '#c89884', '#998878', '#64445d', '#d6b567'),
        ],
    },
    dual: {
        title: 'Dual Contracts',
        year: '1913',
        palettes: [
            palette('Cobalt', '#182c5a', '#526b69', '#1d2a59', '#90a16f', '#caa358', '#f2e6c7'),
            palette('Pine', '#154b3c', '#425a52', '#313f38', '#bd8243', '#e4bf78'),
            palette('Claret', '#732e2e', '#535346', '#3b412b', '#938c56', '#d8ac66'),
            palette('Ochre', '#dda948', '#365968', '#203551', '#569589', '#143554', '#11294e'),
            palette('Aubergine', '#412d50', '#584956', '#472848', '#ad7753', '#dabb7b'),
        ],
    },
    ind: {
        title: 'IND',
        year: '1932',
        palettes: [
            band('Violet', '#624b79'),
            band('Lake blue', '#216689'),
            band('Hunter', '#346f52'),
            band('Vermilion', '#a6382c'),
            band('Marigold', '#d18e1b', '#c7820c'),
        ],
    },
} satisfies Record<Style, { title: string; year: string; palettes: Palette[] }>;

export const broadway: Design = {
    background: 'broadway', style: 'irt', palette: 1, text: panelName, wear: 0.32, gloss: 0.65,
    colors: {
        field: '#404752', rim: '#c8b58d', outer: '#585944', trim: '#919aa0',
        accent: '#ae8137', letter: '#fff1ce',
    },
};

export const initial: Design = { text: 'PRINCE ST', style: 'dual', palette: 0, wear: 0.4 };
export const princeStreet: Design = { ...initial, background: 'prince' };
export const maxLength = 24;
export const alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789 .,'-&!/·";

export function colorsFor(design: Design): Palette {
    const base = styles[design.style].palettes[design.palette];
    // Only a custom color follows the user from cream museum tile to City Hall brick.
    const { glaze } = wallInfo(design);
    const wall = design.colors?.wall ?? glaze ?? base.wall;
    const colors = { ...base, ...design.colors, wall, mortar: design.grout ?? base.mortar, porcelain: design.colors?.wall ?? base.wall };
    // The upright porcelain belongs to the historic artwork even
    // on a different wall or when the background is transparent.
    if (design.tablet === 'panel') colors.porcelain = design.colors?.wall ?? backgrounds.broadway.glaze;
    // Use the selected band color on borderless designs unless the
    // design sets the field explicitly.
    if (borderless(design.tablet)) colors.field = design.colors?.field ?? base.outer;
    const frame = indFrame(design.tablet);
    if (frame?.form === 'lower') {
        // These exits are fired on pale uprights even when the selected
        // palette pairs a dark name tablet with light lettering.
        colors.caption = design.colors?.wall ?? backgrounds.lower42.glaze;
        colors.print = design.colors?.letter ?? colors.ink;
    } else if (frame?.captionColors) {
        colors.caption = frame.captionColors.field;
        colors.print = frame.captionColors.ink;
    } else if (printed(design.tablet)) {
        colors.caption = colors.field;
        colors.print = colors.letter;
    }
    return colors;
}

export function groutColor({ style, wear, grout }: Design) {
    if (grout) return grout;
    const base = Math.round((style === 'ind' ? 123 : 149) - 46 * wear);
    return '#' + [base + 6, base + 2, base - 8].map(n => n.toString(16).padStart(2, '0')).join('');
}

// A raised suffix occupies a single position in both the measured
// line and the installed lettering, including when a name wraps.
export function ordinalKeys(text: string) {
    return text.match(/(?<=\d)(?:ST|ND|RD|TH)\b|./g) ?? [];
}

/** Never silently omit characters from someone's sign. */
export function lettering(input: string, limit = maxLength): { text: string; error?: string } {
    const text = input.trim().replace(/\s+/g, ' ').replace(/[‘’]/g, "'").replace(/[–—]/g, '-').toUpperCase();
    if (!text) return { text: '', error: 'Enter a name to make a mosaic.' };
    if (text.length > limit) return { text: '', error: 'Use up to ' + limit + ' characters.' };
    if (Array.from(text).some((c) => !alphabet.includes(c))) {
        return { text: '', error: "Use A–Z, 0–9, spaces or these marks  . , ' - & ! / ·" };
    }
    return { text };
}
