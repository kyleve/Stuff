import { bartStyles } from './bart.ts';
import { bayFamilies, lightboxCameras, type BayFamily, type BaySign, type BayStyle } from './bay-art.ts';
import { lrvStyles } from './muni-lrv.ts';
import { metroStyles } from './muni-metro.ts';
import { signExamples } from './sign-library.ts';
import { families, type Artwork, type Family } from './signs.ts';
import { stations } from './stations.ts';

export const agencies = { mta: 'MTA', muni: 'Muni', bart: 'BART' };
export type Agency = keyof typeof agencies;
export const allFamilies = { ...families, ...bayFamilies };
export type DesignFamily = Family | BayFamily;
export const familyKeys = Object.keys(allFamilies) as DesignFamily[];

const bayAgencies: Record<BayFamily, Agency> = {
    metro: 'muni', column: 'muni', lrv: 'muni', streetcar: 'muni', stop: 'muni',
    stripe: 'bart', lightbox: 'bart', bartWay: 'bart', bartTrain: 'bart', scenes: 'bart',
};

export function isBay(family: DesignFamily): family is BayFamily {
    return Object.hasOwn(bayFamilies, family);
}

export function agencyFor(family: DesignFamily) {
    return isBay(family) ? bayAgencies[family] : 'mta';
}

export const bayStyles = [...metroStyles, ...lrvStyles, ...bartStyles];
export function bayStyle(id: string) {
    const style = bayStyles.find(style => style.id === id);
    if (!style) throw new Error('Unknown sign style ' + id);
    return style;
}

// Scene cameras reuse the original sign's artwork, fields and SVG. Existing
// view=3d links still open the close-up in the Lightbox editor.
export function bayFamily(sign: BaySign): BayFamily {
    return sign.view && sign.view !== '3d' ? 'scenes' : bayStyle(sign.style).family;
}

export const scenes = [
    { id: 'bart-lightbox', title: 'Station lightbox', view: 'platform' },
    { id: 'bart-arrival', title: 'LED arrival board', view: 'led' },
] as const;

export function bayExample(style: BayStyle, example = style.examples[0]): BaySign {
    return {
        kind: 'bay', style: style.id, name: example.name, line: example.line ?? '',
        detail: example.detail ?? '', option: example.option ?? style.options?.[0] ?? '', wear: 0.1,
    };
}

export function examplesFor(family: DesignFamily): { name: string; design: Artwork; source?: string }[] {
    if (family === 'mosaic') return stations;
    if (!isBay(family)) return signExamples[family];
    if (family === 'scenes') {
        const lightbox = bayStyle('bart-lightbox');
        const arrival = bayStyle('bart-arrival');
        const cameras = Object.keys(lightboxCameras) as (keyof typeof lightboxCameras)[];
        return [
            ...cameras.map(view => ({
                name: lightbox.examples[0].name + ' · ' + lightboxCameras[view],
                design: { ...bayExample(lightbox), view }, source: lightbox.examples[0].source,
            })),
            ...arrival.examples.map(example => ({
                name: example.title, design: { ...bayExample(arrival, example), view: 'led' as const }, source: example.source,
            })),
        ];
    }
    return bayStyles.filter(style => style.family === family).flatMap(style =>
        style.examples.map(example => ({
            name: example.title, design: bayExample(style, example), source: example.source,
        })),
    );
}
