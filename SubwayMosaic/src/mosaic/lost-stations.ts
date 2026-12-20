import type { Station } from './stations.ts';
import { lostWalls } from './walls/lost-catalog.ts';

export const lostExamples: Station[] = [
    {
        name: 'Mott Avenue',
        source: lostWalls.lostMott.photo,
        design: {
            background: 'lostMott', tablet: 'mott', style: 'irt', palette: 0, wear: 0.56,
            text: 'MOTT AVENUE',
            colors: {
                field: '#333d44', outer: '#63819d', rim: '#692f32', trim: '#dfb785',
                accent: '#665047', letter: '#fcf5e6',
            },
        },
    },
    {
        name: 'N.Y. Central Line',
        source: lostWalls.lostCentral.photo,
        design: {
            background: 'lostCentral', tablet: 'inlaidArrow', style: 'irt', palette: 0, wear: 0.62,
            text: 'N.Y. CENTRAL LINE',
            colors: {
                field: '#192e55', outer: '#aa7748', rim: '#421e25', trim: '#e5dbbe',
                accent: '#192e55', letter: '#f6edd7',
            },
        },
    },
    {
        name: 'Pacific Street',
        source: lostWalls.lostPacific.photo,
        design: {
            background: 'lostPacific', style: 'dual', palette: 3, wear: 0.47, text: 'PACIFIC STREET',
            colors: {
                field: '#2f362c', outer: '#ad7d35', rim: '#323432', trim: '#d7a448',
                accent: '#534431', letter: '#e8be6e',
            },
        },
    },
    {
        name: 'To Hudson Tubes',
        source: lostWalls.lostHudson.photo,
        design: {
            background: 'lostHudson', tablet: 'inlaidArrow', style: 'irt', palette: 2, wear: 0.28,
            text: 'TO HUDSON TUBES',
            colors: {
                field: '#4c2023', outer: '#d3a746', rim: '#4c2023', trim: '#4c2023',
                accent: '#e4c783', letter: '#f8e8bf',
            },
        },
    },
    {
        name: 'To Vernon Avenue',
        source: lostWalls.lostVernon.photo,
        design: {
            background: 'lostVernon', tablet: 'inlaidSerif', style: 'irt', palette: 0, wear: 0.4,
            text: 'TO VERNON AVE.',
            colors: {
                field: '#162340', outer: '#384231', rim: '#ded2a7', trim: '#162340',
                accent: '#c09847', letter: '#f2ead0',
            },
        },
    },
    {
        name: '65 St · Rowan Street',
        source: lostWalls.lostRowan.photo,
        design: {
            background: 'lostRowan', style: 'ind', palette: 0, wear: 0.32, text: '65TH ST.',
            directions: [{ text: 'ROWAN ST', arrow: 'right' }],
            colors: { field: '#16171d', outer: '#6a4f74', letter: '#f8f6ee' },
        },
    },
    {
        name: '23 St · Ely Avenue',
        source: lostWalls.lostEly.photo,
        design: {
            background: 'lostEly', style: 'ind', palette: 3, wear: 0.46, text: '23RD ST.- ELY AVE.',
            directions: [{ text: '23RD ST', arrow: 'left' }],
            colors: { field: '#292832', outer: '#98492b', letter: '#f4f3ee' },
        },
    },
    {
        name: 'Van Wyck Boulevard',
        source: lostWalls.lostVan.photo,
        design: {
            background: 'lostVan', style: 'ind', palette: 4, wear: 0.24, text: 'VAN WYCK BLVD.',
            directions: [{ text: 'BRIARWOOD', arrow: 'none' }],
            colors: { field: '#191a1b', outer: '#dbab49', letter: '#f8f7ee' },
        },
    },
];
