import type { Lighting } from './lighting.ts';
import type { View } from './layout.ts';
import { fontFamily, type Measure } from './sign-layout.ts';

export { rect, type Measure } from './sign-layout.ts';
export type { View } from './layout.ts';

export const bayFamilies = {
    metro: 'Metro wall', column: 'Column', lrv: 'Light rail', streetcar: 'Streetcar', stop: 'Cable car',
    stripe: 'Platform', lightbox: 'Lightbox', bartWay: 'Wayfinding', bartTrain: 'Train', scenes: 'Scenes',
};

export type BayFamily = keyof typeof bayFamilies;

export const lightboxCameras = {
    platform: 'Platform', across: 'Across the tracks', passenger: 'Passenger', close: 'Close-up',
};

export function isLightboxCamera(view: string): view is keyof typeof lightboxCameras {
    return Object.hasOwn(lightboxCameras, view);
}

export interface BaySign {
    kind: 'bay';
    style: string;
    name: string;
    line: string;
    detail: string;
    option: string;
    wear: number;
    lighting?: Lighting;
    view?: '3d' | keyof typeof lightboxCameras | 'led';
}

export function isWideScene(sign: BaySign) {
    return sign.view === 'platform' || sign.view === 'across' || sign.view === 'passenger';
}

// Each drawing owns the fittings immediately around its sign. Export can
// omit them or extend them to the full wallpaper without moving the face.
export interface BayPanel {
    width: number;
    height: number;
    face: string;
    blindSplit?: number;
    background: (view: View) => string;
}

export interface BayExample {
    title: string;
    source: string;
    name: string;
    line?: string;
    detail?: string;
    option?: string;
}

export interface BayStyle {
    id: string;
    family: BayFamily;
    title: string;
    nameLabel?: string;
    lineLabel?: string;
    detailLabel?: string;
    optionLabel?: string;
    nameLimit?: number;
    detailLimit?: number;
    lineLimit?: number;
    options?: string[];
    examples: BayExample[];
    render: (sign: BaySign, measure: Measure) => BayPanel;
}

// Draw the same Muni emblem in the header and on the Market Street walls.
// Its coordinate system is 445 by 218.
export const wormPath = 'M1 214V50C1 -16 95 -16 95 50V129Q95 138 103 133V50C103 -16 197 -16 197 50V151C197 184 257 184 257 151V50C257 -16 351 -16 351 50V129C351 136 359 136 359 129V4H377V145C377 176 333 176 333 145V68C333 29 275 29 275 68V162C275 232 179 232 179 162V68C179 29 120 29 120 68V145C120 176 77 176 77 145V68C77 29 19 29 19 68V214Z M26 214V72C26 40 70 40 70 72V151C70 185 128 185 128 151V72C128 40 172 40 172 72V214H154V87C154 80 146 80 146 87V163C146 232 52 232 52 163V87C52 80 44 80 44 87V214Z M205 4H223V129C223 136 231 136 231 129V4H249V145C249 176 205 176 205 145Z M282 214V72C282 40 326 40 326 72V151C326 185 384 185 384 151V4H402V163C402 232 308 232 308 163V87C308 80 300 80 300 87V214Z M410 4H445V214H410Z';

// Use the black and blue monogram on a light field, viewBox 0 0 100 64.
export const bartPath = `<g>
    <path fill="#101820" fill-rule="evenodd" d="M1 1H15V18A26 25 0 1 1 1 40ZM15 39A12.5 12.5 0 1 0 40 39A12.5 12.5 0 1 0 15 39"/>
    <path fill="#008bc0" fill-rule="evenodd" d="M84 14H98V63H84V59A26 25 0 1 1 84 18ZM84 39A12.5 12.5 0 1 0 59 39A12.5 12.5 0 1 0 84 39"/>
</g>`;

export function escapeText(value: string) {
    return value.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;');
}

export function text(
    measure: Measure, value: string, x: number, baseline: number, size: number, maxWidth: number,
    color: string, weight = 700, anchor: 'start' | 'middle' | 'end' = 'start', family = fontFamily,
) {
    if (!value) return '';
    const width = Math.min(maxWidth, measure(value, size, weight, family));
    const font = escapeText(family).replaceAll('"', '&quot;');
    return `<text x="${x}" y="${baseline}" text-anchor="${anchor}" font-family="${font}" font-size="${size}" font-weight="${weight}" textLength="${width}" lengthAdjust="spacingAndGlyphs" fill="${color}">${escapeText(value)}</text>`;
}
