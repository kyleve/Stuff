import { streets } from '../streets/street.ts';
import { bartStyles } from './bart/bart.ts';
import { bayFamilies, type BayFamily, type BaySign, type BayStyle } from './bay/bay-art.ts';
import { lrvStyles } from './muni/muni-lrv.ts';
import { metroStyles } from './muni/muni-metro.ts';
import { signExamples } from './mta/sign-library.ts';
import { families, type Artwork, type Family } from './signs.ts';
import { stations } from '../mosaic/stations.ts';

export const agencies = { mta: 'MTA', muni: 'Muni', bart: 'BART' };
export type Agency = keyof typeof agencies;
export const systems = { ...agencies, sf: 'San Francisco' };
export const allFamilies = { ...families, ...bayFamilies, street: 'Street names' };
export type DesignFamily = Family | BayFamily | 'street';
export const familyKeys = Object.keys(allFamilies) as DesignFamily[];

const bayAgencies: Record<BayFamily, Agency> = {
    metro: 'muni', column: 'muni', lrv: 'muni', streetcar: 'muni', stop: 'muni',
    stripe: 'bart', lightbox: 'bart', bartWay: 'bart', bartTrain: 'bart', bartArrivals: 'bart',
};

export function isBay(family: DesignFamily): family is BayFamily {
    return Object.hasOwn(bayFamilies, family);
}

export function systemFor(family: DesignFamily): keyof typeof systems {
    if (family === 'street') return 'sf';
    return isBay(family) ? bayAgencies[family] : 'mta';
}

export const bayStyles = [...metroStyles, ...lrvStyles, ...bartStyles];
export function bayStyle(id: string) {
    const style = bayStyles.find(style => style.id === id);
    if (!style) throw new Error('Unknown sign style ' + id);
    return style;
}

export function familyFor(design: Artwork): DesignFamily {
    if (!('kind' in design)) return 'mosaic';
    return design.kind === 'bay' ? bayStyle(design.style).family : design.kind;
}

// Keep the original view IDs in shared lightbox and arrival board links.
export function modelView(style: string): BaySign['view'] {
    if (style === 'bart-lightbox') return '3d';
    if (style === 'bart-arrival') return 'led';
    return 'model';
}

export type Rendering = '2d' | '3d' | 'flat';

export function renderExample(design: Artwork, mode: Rendering): Artwork {
    if ('kind' in design && design.kind === 'street') return design;
    if ('kind' in design && design.kind === 'bay') {
        return { ...design, view: mode === '3d' ? modelView(design.style) : undefined };
    }
    if (mode === '3d') return { ...design, view: 'model' };
    if (mode === 'flat' && 'kind' in design) return { ...design, flat: true };
    return design;
}

export function bayExample(style: BayStyle, example = style.examples[0]): BaySign {
    return {
        kind: 'bay', style: style.id, name: example.name, line: example.line ?? '',
        detail: example.detail ?? '', option: example.option ?? style.options?.[0] ?? '', wear: 0.1,
    };
}

export function examplesFor(family: DesignFamily): { name: string; design: Artwork; source?: string }[] {
    if (family === 'street') return streets;
    if (family === 'mosaic') return stations;
    if (!isBay(family)) return signExamples[family];
    return bayStyles.filter(style => style.family === family).flatMap(style =>
        style.examples.map(example => ({
            name: example.title, design: bayExample(style, example), source: example.source,
        })),
    );
}
