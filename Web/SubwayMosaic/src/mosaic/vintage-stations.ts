import type { Design } from './design.ts';
import type { Station } from './stations.ts';
import { vintageWalls, type VintageWall } from './walls/vintage-catalog.ts';

function sign(background: VintageWall, text: string, field: string, letter: string, options: Partial<Design> = {}): Station {
    const { title, photo } = vintageWalls[background];
    return {
        name: title, source: photo,
        design: {
            style: 'irt', tablet: 'enamel', background, text, palette: 1, wear: 0.35,
            colors: { field, letter, outer: '#222225', trim: '#46372e', rim: '#71675b', accent: '#b6ad98' },
            ...options,
        },
    };
}

export const vintageExamples: Station[] = [
    sign('westEnd', '50TH. STREET', '#172339', '#fff7e5', { tablet: 'serifEnamel', ordinals: true }),
    sign('bergen', "BERG'N", '#fff4e1', '#272027'),
    sign('pier23', '23', '#e5e3db', '#1b1a1f', { tablet: 'painted' }),
    sign('westFourth', '4', '#d6cec2', '#241f1e', { wear: 0.56 }),
    sign('continental', 'CONTINENTAL AVE.', '#ebebde', '#10171f', { tablet: 'pillar', line2: 'FOREST HILLS', layout: 'equal' }),
    sign('lexington59', '59', '#2c3232', '#f3efdb', { tablet: 'stencil' }),
    sign('woodside', '61 ST.', '#121926', '#fff6e4'),
];
