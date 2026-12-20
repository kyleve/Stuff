import { initial, type Design } from './design.ts';

export interface Station {
    name: string;
    source?: string;
    design: Design;
}

// Each photograph anchors the spelling, colors and arrow direction to one
// platform. The opposite platform may point to a different exit.
const commons = 'https://commons.wikimedia.org/wiki/File:';

export const stations: Station[] = [
    {
        name: '81 St – Museum of Natural History',
        source: commons + '81_Street_wall_vc.jpg',
        design: {
            style: 'ind', palette: 0, wear: 0.4,
            text: '81ST ST.·MUSEUM OF', line2: 'NATURAL HISTORY.', layout: 'equal',
            directions: [{ text: 'MUSEUM', arrow: 'left' }],
            motif: 'monarch',
            colors: { field: '#221f4b', outer: '#101314', letter: '#f6ebd3', wall: '#efe9d9' },
        },
    },
    {
        name: 'Prince St',
        source: commons + 'Prince_Street_BMT_002.JPG',
        design: { ...initial },
    },
    {
        name: 'Columbus Circle',
        source: commons + 'Columbus_Circle_Mosaic_Tile.jpg',
        design: {
            style: 'irt', palette: 0, wear: 0.3, text: 'COLUMBUS CIRCLE',
            colors: { field: '#163621', outer: '#767766', rim: '#ebdbc1', trim: '#4c5d4c', accent: '#bd9067' },
        },
    },
    {
        name: '23 St',
        source: commons + 'IND_Eighth_23rd_Street_Mosaic_Name_Tablet.jpg',
        design: {
            style: 'ind', palette: 4, wear: 0.2, text: '23RD ST.',
            directions: [{ text: '25', arrow: 'right' }],
        },
    },
    {
        name: 'Columbia University',
        source: commons + '116th_Street_Columbia_University_Mosaic_Tile.jpg',
        design: {
            style: 'irt', palette: 1, wear: 0.45,
            text: 'COLUMBIA', line2: 'UNIVERSITY', layout: 'equal',
            directions: [{ text: '116TH ST', arrow: 'left' }],
            colors: { field: '#141329', outer: '#315782', rim: '#5e624b', trim: '#374c4b', accent: '#b18b5a' },
        },
    },
    {
        name: 'Canal St',
        source: commons + 'Canal_Street_Mosaic_Tile.jpg',
        design: {
            style: 'dual', palette: 3, wear: 0.35, text: 'CANAL ST.',
            colors: { field: '#dcca82', outer: '#9b5741', rim: '#7a3729', trim: '#6a9280', accent: '#bf8a59' },
        },
    },
    {
        name: 'Grand Av – Newtown',
        source: commons + 'IND_Queens_Boulevard_Grand_Avenue-Newton_Mosaic.jpg',
        design: {
            style: 'ind', palette: 1, wear: 0.25,
            text: 'GRAND AVE.', line2: 'NEWTOWN', layout: 'subtitle',
            directions: [{ text: '54TH AVE', arrow: 'left' }],
            colors: { outer: '#427fb0' },
        },
    },
    {
        name: 'Wall St',
        source: commons + 'Wall_Street_Mosaic_Tile.jpg',
        design: {
            style: 'irt', palette: 0, wear: 0.25, text: 'WALL ST',
            colors: { field: '#19152f', outer: '#9ea685', rim: '#8a9677', trim: '#354843', accent: '#d8ad63' },
        },
    },
    {
        name: 'Montrose Av',
        source: commons + 'Montrose_Avenue_Mosaic_Tile_005.jpg',
        design: {
            style: 'dual', palette: 4, wear: 0.55, text: 'MONTROSE AVE',
            colors: { field: '#3a3355', outer: '#9f8860', rim: '#413f73', trim: '#d6a448', accent: '#383462' },
        },
    },
    {
        name: '46 St',
        source: commons + 'IND_Queens_Boulevard_46th_Street_Mosaic.jpg',
        design: {
            style: 'ind', palette: 0, wear: 0.3, text: '46TH ST.',
            directions: [{ text: '48TH ST', arrow: 'left' }],
            colors: { outer: '#49436c' },
        },
    },
    {
        name: 'Christopher St – Sheridan Sq',
        source: commons + 'Christopher_Street_Sheridan_Square_Mosaic_Tile.jpg',
        design: {
            style: 'dual', palette: 1, wear: 0.55,
            text: 'CHRISTOPHER ST.', line2: 'SHERIDAN SQ.', layout: 'equal',
            colors: { field: '#1c3126', outer: '#223441', rim: '#42504e', trim: '#636f66', accent: '#d0ba79' },
        },
    },
    {
        name: 'Spring St',
        source: commons + 'Spring_Street_Station_Mosaic_Tile_007.jpg',
        design: {
            style: 'irt', palette: 1, wear: 0.5, text: 'SPRING ST',
            colors: { field: '#181829', outer: '#90999c', rim: '#738985', trim: '#455d6c', accent: '#c58a4e' },
        },
    },
    {
        name: 'Coney Island (concept)',
        design: {
            style: 'irt', palette: 1, wear: 0.4,
            text: 'CONEY ISLAND', line2: 'STILLWELL AV', layout: 'subtitle',
            directions: [{ text: 'BEACH', arrow: 'left' }, { text: 'TRAINS', arrow: 'right' }],
        },
    },
];
