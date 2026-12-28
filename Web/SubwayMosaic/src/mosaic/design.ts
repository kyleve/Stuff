import { backgrounds, type Background } from './walls/catalog.ts';
import type { Lighting } from '../rendering/lighting.ts';
import type { Material } from '../rendering/geometry.ts';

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
const indTablets = {
    indName: 'IND · Name tablet',
    indEighth: 'IND · Eighth Avenue',
    indLower: 'IND · Lower level, paired exits',
    indLowerStack: 'IND · Lower level, stacked exits',
    indMidtown: 'IND · Midtown',
    indFourteenth: 'IND · 14 St replacement',
    indHarlem: 'IND · Harlem wide spacing',
    indConcourse: 'IND · Concourse Line',
    indMuseum: 'IND · Museum, tile exit',
    indMuseumGlass: 'IND · Museum, glass exit',
    indSoldier: 'IND · White tile surround',
    indMixed: 'IND · Mixed glass',
    indUnruled: 'IND · Suffix without rule',
    indOpen: 'IND · Spaced exit words',
    indCaption: 'IND · Tile caption',
    indNumber: 'IND · Eighth Avenue numerals',
    indMuseumNumber: 'IND · Museum numerals',
    indInlay: 'IND · Inlaid band',
    indHigh: 'IND · Raised inlay',
    indLow: 'IND · Lowered inlay',
    indMarker: 'IND · Trackside plaque',
    indRibbon: 'IND · Mixed-case ribbon',
    indFramed: 'IND · Framed caption',
    indSpaced: 'IND · Spaced caption',
    indStairLeft: 'IND · Stairway arrow left',
    indStairRight: 'IND · Stairway arrow right',
    indStairBoth: 'IND · Stairway double arrow',
    indStairShort: 'IND · Compact double arrow',
    indGuideLeft: 'IND · Concourse arrow left',
    indGuideRight: 'IND · Concourse arrow right',
};
export type IndTablet = keyof typeof indTablets;
export const tablets = { ...historicTablets, ...canarsieTablets, ...indTablets };
export type Tablet = keyof typeof tablets;

export function isHistoricTablet(id?: Tablet): id is HistoricTablet {
    return !!id && Object.hasOwn(historicTablets, id);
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

export function isIndTablet(id?: Tablet): id is IndTablet {
    return !!id && Object.hasOwn(indTablets, id);
}

// Measurement, placement, color controls and the catalog all need the
// same distinction. Several frames differ only in spacing or finish.
export function indForm(id?: Tablet) {
    if (!isIndTablet(id)) return;
    switch (id) {
        case 'indMidtown': case 'indFourteenth':
        case 'indName': case 'indEighth': case 'indHarlem': case 'indConcourse': case 'indSoldier': case 'indMixed': case 'indUnruled': case 'indOpen': return 'name';
        case 'indLower': case 'indLowerStack': return 'lower';
        case 'indMuseum': case 'indMuseumGlass': return 'museum';
        case 'indCaption': case 'indNumber': case 'indMuseumNumber': case 'indFramed': case 'indSpaced': return 'squares';
        case 'indInlay': case 'indHigh': case 'indLow': return 'band';
        case 'indMarker': return 'marker';
        case 'indRibbon': return 'ribbon';
        case 'indGuideLeft': case 'indGuideRight': return 'guide';
        case 'indStairLeft': case 'indStairRight': case 'indStairBoth': case 'indStairShort': return 'stair';
        default: return id satisfies never;
    }
}

export function eighthLettering(frame?: Tablet) {
    return frame === 'indEighth' || frame === 'indHarlem' || frame === 'indMidtown' || frame === 'indFourteenth'
        || frame === 'indLower' || frame === 'indLowerStack';
}

export function printed(id?: Tablet) {
    const form = indForm(id);
    return form === 'squares' || form === 'marker' || form === 'ribbon';
}

export function borderless(id?: Tablet) {
    const form = indForm(id);
    return !!form && form !== 'name' && form !== 'museum' && form !== 'band';
}

export function tabletStyle(id: Tablet): Style {
    if (isHistoricTablet(id)) return 'irt';
    if (isCanarsie(id)) return 'dual';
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
    badge?: string;
    ordinals?: true;
    palette: number;
    wear: number;
    lighting?: Lighting;
    line2?: string;
    layout?: 'equal' | 'subtitle';
    directions?: Direction[];
    motif?: Motif;
    colors?: Partial<Record<TileColor, string>>;
    grout?: string;
    gloss?: number;
    light?: number;
    overhead?: number;
    paint?: { tile: number; color: string }[];
}

export const finishKeys = ['gloss', 'light', 'overhead'] as const;

// A manual level follows the draft between environments. Otherwise a
// studio or daylight exposure starts without a fluorescent reflection.
export function overheadLevel({ overhead, lighting = 'station' }: Design) {
    return overhead ?? (lighting === 'station' ? .10 : lighting === 'night' ? .08 : 0);
}

const enamel = {
    umber: '#865331', ochre: '#c09257', porcelain: '#edeae2',
    ink: '#191713', caption: '#191713', print: '#f3eee1', ivory: '#fff1cd', orange: '#ee8321', gold: '#edb33d',
    ocean: '#2c5982', sky: '#83bbca', leaf: '#42744c', coral: '#cc513c',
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
            palette('Cobalt', '#172f5e', '#516c74', '#1e3461', '#899672', '#cba14d'),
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
        field: '#1c314d', rim: '#d3b678', outer: '#46503b', trim: '#697f9f',
        accent: '#ae8137', letter: '#fff1ce',
    },
};

export const initial: Design = { text: 'PRINCE ST', style: 'dual', palette: 0, wear: 0.4 };
export const princeStreet: Design = { ...initial, background: 'prince' };
export const maxLength = 24;
export const alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789 .,'-&!/·";

// Station glazes belong to the selected wall. Only a custom material
// should follow the user from cream museum tile to City Hall brick.
const wallGlazes: Partial<Record<Background, string>> = {
    upper145: '#b3b0a8', heights168: '#eceadf', harlem125: '#dbceb9',
    stairHall: '#e7ddcc',
    fifthLower: '#e6ddcf', fifthUpper: '#a6291f',
    jamaicaPlatform: '#d1c2a7', jamaicaPassage: '#d6c6b9', lostMott: '#dccdb2',
    westEnd: '#394034', woodside: '#82b1d7', bergen: '#5c5361', continental: '#39322d',
    lexington59: '#2c3232', westFourth: '#393933',
    city: '#b47b56', viaduct: '#d4d9d5', bleecker: '#ece9dd',
};

export function colorsFor(design: Design): Palette {
    const base = styles[design.style].palettes[design.palette];
    const key = design.background ?? 'plain';
    const backdrop = backgrounds[key];
    const glaze = 'glaze' in backdrop ? backdrop.glaze : wallGlazes[key];
    const wall = design.colors?.wall ?? glaze ?? base.wall;
    const colors = { ...base, ...design.colors, wall, porcelain: design.colors?.wall ?? base.wall };
    // Use the selected band color on borderless designs unless the
    // design sets the field explicitly.
    if (borderless(design.tablet)) colors.field = design.colors?.field ?? base.outer;
    if (printed(design.tablet) || indForm(design.tablet) === 'lower') {
        colors.caption = indForm(design.tablet) === 'lower'
            ? design.colors?.wall ?? backgrounds.lower42.glaze : colors.field;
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
