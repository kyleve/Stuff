import { scottCorner, villageCorner, type Intersection } from './corner.ts';
import { cornelia, scott, type SanFranciscoSign, type StreetSign } from './street.ts';
import type { NewYorkPlate } from './new-york/styles.ts';

const corner = 'https://opensfhistory.org/Display/wnp28.2826.jpg';
const coso = 'https://opensfhistory.org/Display/wnp27.1201.jpg';
const guide = 'https://www.fogcitytype.com/stories/sf-street-sign-field-guide';

function example(name: string, era: SanFranciscoSign['era'], block: string, arrow: SanFranciscoSign['arrow'], source = guide) {
    return { name, source, design: { ...scott, name, era, block, arrow } };
}

export const streets = [
    { name: 'Scott', source: corner, design: scott },
    example('O’Farrell', 'embossed', '2000', 'right', corner),
    example('Parker', 'embossed', '100', 'right'),
    example('Euclid', 'embossed', '500', 'right'),
    example('Coso Ave', 'blue', '', 'right', coso),
    example('Octavia', 'highway', '3200', 'left'),
    example('Castro', 'aluminum', '500', 'right'),
    example('Hickory', 'modern', '500', 'left'),
];

const humpbacks = 'https://forgotten-ny.com/2016/02/manhattan-bronx-classic-humpback-street-signs/';
const codes = 'https://forgotten-ny.com/2000/06/color-coded-signs-of-the-60s-the-late-lamented-dot-street-signs-get-their-own-page/';
const village = 'https://www.urbanhikerguide.com/destinations/cornelia-street';
const drawings = 'https://a856-cityrecord.nyc.gov/Search/GetFile?documentId=27932&requestId=20200707101&requestStatus=Archived&sectionId=6#page=';

function plate(design: NewYorkPlate, source: string) {
    const wear = design.era === 'modern' ? .18 : .52;
    return { name: design.name, source, design: { kind: 'street', city: 'nyc', wear, ...design } as const };
}

export const newYorkStreets = [
    { name: cornelia.name, source: village, design: cornelia },
    plate({ name: 'Fulton St', era: 'modern' }, drawings + '52'),
    plate({ name: 'Beekman Ave', era: 'humpback', cross: 'Beech Terr.' }, humpbacks),
    plate({ name: 'E. 3rd St', era: 'humpback', cross: '1st Ave' }, humpbacks),
    plate({ name: 'Broadway', era: 'borough', borough: 'manhattan' }, codes),
    plate({ name: 'Webb Av', era: 'borough', borough: 'bronx' }, codes),
    plate({ name: 'Sheepshead Bay Rd', era: 'borough', borough: 'brooklyn' }, codes),
    plate({ name: 'Colden St', era: 'borough', borough: 'queens' }, codes),
    plate({ name: 'Richmond Av', era: 'borough', borough: 'staten' }, codes),
    plate({ name: 'Metropolitan Av', era: 'modern' }, drawings + '16'),
    plate({ name: 'Bleecker St', era: 'modern', district: cornelia.district }, village),
];

function intersection(design: Intersection, source: string) {
    return { name: design.first.name + ' & ' + design.second.name, source, design };
}

export const haightCorner = {
    kind: 'street', city: 'sf', wear: .22, mount: 'bands', angle: 'balanced',
    first: { name: 'Haight', era: 'highway', block: '1500', arrow: 'left' },
    second: { name: 'Ashbury', era: 'same', block: '600', arrow: 'right' },
} satisfies Intersection;

export const eastVillageCorner = {
    kind: 'street', city: 'nyc', wear: .62, mount: 'lamp', angle: 'balanced',
    first: { name: 'E. 3rd St', era: 'humpback' },
    second: { name: '1st Ave', era: 'same' },
} satisfies Intersection;

export const sanFranciscoCorners = [
    intersection(scottCorner, corner),
    intersection(haightCorner, 'https://www.kqed.org/news/11748384/corner-of-haight-and-ashbury-in-san-francisco-declared-national-treasure'),
];

export const newYorkCorners = [
    intersection(villageCorner, village),
    intersection(eastVillageCorner, humpbacks),
];

export function styleReference(sign: StreetSign) {
    if (sign.city === 'sf') {
        if (sign.era === 'embossed') return ['Scott at O’Farrell', corner];
        if (sign.era === 'blue') return ['Coso at Montezuma', coso];
        return ['Photo guide', guide];
    }
    if (sign.era === 'humpback') return ['Enamel examples', humpbacks];
    if (sign.era === 'borough') return ['Borough colors', codes];
    return sign.district !== undefined ? ['Cornelia & Bleecker', village] : ['DOT drawings', drawings + '52'];
}
