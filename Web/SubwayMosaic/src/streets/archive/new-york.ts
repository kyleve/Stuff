import { villageCorner } from '../corner.ts';
import { eastVillageCorner } from '../examples.ts';
import type { Place } from './places.ts';

const commons = 'https://commons.wikimedia.org/wiki/File:';
const tribeca = { era: 'modern', district: 'Tribeca South Historic District' } as const;

export const newYork: Place[] = [
    {
        name: 'E 61 St & 2 Av', neighborhood: 'Upper East Side · Manhattan', aliases: 'East 61st Street Second Avenue',
        longitude: -73.963424, latitude: 40.761859,
        photos: [{
            id: 'evans-1938', date: 'Summer 1938', credit: 'Walker Evans · Library of Congress', license: 'Public domain',
            source: 'https://www.loc.gov/item/2017732867/',
            description: 'Above the one-way arrow, the crest of East 61st Street carries the name of Second Avenue.',
            reconstruction: 'The second blade is nearly edge-on. Its face is inferred from the first.',
            design: {
                kind: 'street', city: 'nyc', wear: .4, mount: 'lamp', angle: 'first',
                first: { name: 'E. 61 St.', era: 'humpback' }, second: { name: '2nd Ave.', era: 'same' },
            },
        }],
    },
    {
        name: 'Cornelia St & Bleecker St', neighborhood: 'Greenwich Village · Manhattan', aliases: 'West Village',
        longitude: -74.002943, latitude: 40.731136,
        photos: [{
            id: 'cornelia', date: 'Undated', credit: 'Urban Hiker Guide',
            source: 'https://www.urbanhikerguide.com/destinations/cornelia-street',
            external: 'https://static.wixstatic.com/media/8cfac7_e62c656c56014617ad67f2d3d02b71d5~mv2.jpg/v1/fill/w_900,h_1200,al_c,q_85,usm_0.66_1.00_0.01,enc_avif,quality_auto/Cornelia%202_edited.jpg',
            description: 'Brown blades stand out against a brick wall and fire escape. Cornelia projects to the right.',
            reconstruction: 'Both streets use the Greenwich Village district heading. The one-way sign is omitted.',
            design: villageCorner,
        }],
    },
    {
        name: 'E 3 St & 1 Av', neighborhood: 'East Village · Manhattan', aliases: 'East Third Street First Avenue',
        longitude: -73.987502, latitude: 40.724584,
        photos: [{
            id: 'east-third', date: 'Undated', credit: 'Via Forgotten New York',
            source: 'https://forgotten-ny.com/2016/02/manhattan-bronx-classic-humpback-street-signs/',
            external: 'https://forgotten-ny.com/wp-content/uploads/2016/02/1st-3rd.jpg',
            description: 'The two loose enamel signs mirror each other. Each crest names the other street.',
            reconstruction: 'The pin marks the intersection named on the plates. The original mount is unknown.',
            design: eastVillageCorner,
        }],
    },
    {
        name: 'Chambers St & W Broadway', neighborhood: 'Tribeca · Manhattan', aliases: 'West Broadway',
        longitude: -74.009239, latitude: 40.71552,
        photos: [{
            id: 'chambers-2019', date: '2019', credit: 'Tdorante10', license: 'CC BY-SA 4.0',
            source: commons + 'Chambers_St_W_Bway_td_(2019-08-23)_07_-_Capital_One_(90_West_Broadway).jpg',
            description: 'The Chambers Street blade is visible above a one-way arrow at the southwest corner of the Gerken Building.',
            reconstruction: 'The copy uses the front-facing blade and an estimated district heading.',
            design: { kind: 'street', city: 'nyc', name: 'CHAMBERS ST', wear: .35, ...tribeca },
        }, {
            id: 'chambers-2022', date: '2022', credit: 'Tdorante10', license: 'CC BY-SA 4.0',
            source: commons + 'Chambers_St_W_Bway_td_(2022-03-28)_10.jpg',
            description: 'From another angle at the same southwest corner, West Broadway faces the camera under the scaffolding.',
            reconstruction: 'This copy follows the other face. The views do not establish when either sign was installed.',
            design: { kind: 'street', city: 'nyc', name: 'W BROADWAY', wear: .38, ...tribeca },
        }],
    },
    {
        name: 'Barrow St & Sheridan Sq', neighborhood: 'West Village · Manhattan', aliases: 'Greenwich Village',
        longitude: -74.001965, latitude: 40.732895,
        photos: [{
            id: 'barrow', date: '2024', credit: 'Kidfly182', license: 'CC BY 4.0',
            source: commons + 'Barrow_Street_Sign.jpg',
            description: 'Two brown blades appear almost parallel from below, with Barrow above Sheridan Square.',
            reconstruction: 'The pair opens at right angles with the editor’s standard district strip.',
            design: {
                kind: 'street', city: 'nyc', wear: .33, mount: 'bands', angle: 'balanced',
                first: { name: 'BARROW ST', era: 'modern', district: 'Greenwich Village Historic District' },
                second: { name: 'SHERIDAN SQ', era: 'same' },
            },
        }],
    },
    {
        name: 'Amsterdam Av near W 71 St', neighborhood: 'Upper West Side · Manhattan', aliases: 'West 71st Street',
        // The camera position is recorded, but the cross street is not confirmed.
        longitude: -73.982306, latitude: 40.777556,
        photos: [{
            id: 'amsterdam-2005', date: '2005', credit: 'DanTD', license: 'CC BY-SA 3.0',
            source: commons + 'Old_Amsterdam_Avenue_Signs.jpg',
            description: 'A yellow Manhattan sign and a newer green one share the frame. The pin marks the approximate camera position.',
            reconstruction: 'The copy isolates the older yellow blade with its small second line.',
            design: { kind: 'street', city: 'nyc', name: 'Amsterdam Av', era: 'borough', borough: 'manhattan', wear: .36 },
        }],
    },
    {
        name: 'Washington St & Plymouth St', neighborhood: 'DUMBO · Brooklyn',
        longitude: -73.989454, latitude: 40.703857,
        photos: [{
            id: 'dumbo', date: '2019', credit: 'Wgreaves', license: 'CC BY-SA 4.0',
            source: commons + 'DUMBO_Historic_District_street_signs.jpg',
            description: 'The narrow black strips spell out DUMBO Historic District above both names.',
            reconstruction: 'Plymouth projects right and Washington left. The two brackets use the same galvanized post.',
            design: {
                kind: 'street', city: 'nyc', wear: .16, mount: 'bands', angle: 'balanced',
                first: { name: 'Plymouth St', era: 'modern', district: 'DUMBO Historic District' },
                second: { name: 'Washington St', era: 'same' },
            },
        }],
    },
    {
        name: 'Marcy Av & Fulton St', neighborhood: 'Bedford-Stuyvesant · Brooklyn', aliases: 'Bed Stuy',
        longitude: -73.946274, latitude: 40.680213,
        photos: [{
            id: 'marcy', date: '2012', credit: 'Андрей Романенко', license: 'CC BY-SA 3.0',
            source: commons + 'Marcy_Avenue_(Brooklyn),_street_sign.JPG',
            description: 'Marcy Avenue projects from a band on a black lamppost. An honorary name hangs below.',
            reconstruction: 'The pair includes the partly hidden Fulton Street blade and omits the honorary sign.',
            design: {
                kind: 'street', city: 'nyc', wear: .2, mount: 'lamp', angle: 'first',
                first: { name: 'Marcy Av', era: 'modern' }, second: { name: 'Fulton St', era: 'same' },
            },
        }],
    },
    {
        name: '35 Av & 81 St', neighborhood: 'Jackson Heights · Queens', aliases: 'Scrabble',
        longitude: -73.885613, latitude: 40.75169,
        photos: [{
            id: 'jackson-heights', date: '2007', credit: 'Clark Gregor', license: 'CC BY 2.0',
            source: commons + '35_Av_Scrabble_street_sign.jpg',
            description: 'The upper sign assigns point values to the letters in 35th Avenue. A conventional 35 AV hangs underneath.',
            reconstruction: 'The copy follows the lower district blade. The point values belong to the upper sign only.',
            design: { kind: 'street', city: 'nyc', name: '35 AV', era: 'modern', district: 'Jackson Heights Historic District', wear: .24 },
        }],
    },
    {
        name: '149 St & Jamaica Av', neighborhood: 'Jamaica · Queens',
        longitude: -73.805515, latitude: 40.701881,
        photos: [{
            id: 'jamaica', date: 'By 2014', credit: 'Forgotten New York',
            source: 'https://forgotten-ny.com/2017/04/last-queens-color-coded-street-signs/',
            external: 'https://forgotten-ny.com/wp-content/uploads/2017/04/149.st_.jpg',
            description: 'The blue-on-white Queens sign sits between two one-way arrows. The source dates removal to 2014.',
            reconstruction: 'The copy uses the borough color scheme. The photograph’s exact date is unknown.',
            design: { kind: 'street', city: 'nyc', name: '149 St', era: 'borough', borough: 'queens', wear: .48 },
        }],
    },
    {
        name: 'E 161 St & Grand Concourse', neighborhood: 'Concourse · The Bronx', aliases: 'East 161st Street',
        longitude: -73.922668, latitude: 40.826901,
        photos: [{
            id: 'grand-concourse', date: '2017', credit: 'JR11288', license: 'CC BY-SA 4.0',
            source: commons + 'Bronx_Courthouse_from_the_intersection.jpg',
            description: 'Grand Concourse catches the light on the left. East 161st Street falls into the shadow of the courthouse.',
            reconstruction: 'Both use the Grand Concourse district treatment. The small heading is hard to read in the photo.',
            design: {
                kind: 'street', city: 'nyc', wear: .22, mount: 'lamp', angle: 'second',
                first: { name: 'E 161 St', era: 'modern', district: 'Grand Concourse Historic District' },
                second: { name: 'Grand Concourse', era: 'same' },
            },
        }],
    },
    {
        name: 'Sand Ln & Father Capodanno Blvd', neighborhood: 'South Beach · Staten Island', aliases: 'Sand Lane Arrochar',
        longitude: -74.066626, latitude: 40.590342,
        photos: [{
            id: 'sand-lane', date: '2018', credit: 'Tdorante10', license: 'CC BY-SA 4.0',
            source: commons + 'F_Capodanno_Bl_Sand_Ln_td_10.jpg',
            description: 'Only a ghost of the letters SAND LA remains above the yellow signal.',
            reconstruction: 'The copy restores contrast using standard green. The original color cannot be read from the photo.',
            design: { kind: 'street', city: 'nyc', name: 'SAND LA', era: 'modern', wear: .84 },
        }],
    },
];
