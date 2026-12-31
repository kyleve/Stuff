import { scottCorner } from '../corner.ts';
import { haightCorner } from '../examples.ts';
import type { Place } from './places.ts';

const guide = 'https://www.fogcitytype.com/stories/sf-street-sign-field-guide';
const fieldPhoto = 'https://images.squarespace-cdn.com/content/v1/605aa57db04a457a373a2fdc/';
const commons = 'https://commons.wikimedia.org/wiki/File:';

export const sanFrancisco: Place[] = [
    {
        name: 'Haight & Ashbury', neighborhood: 'Haight-Ashbury', aliases: 'Haight St Ashbury St Upper Haight',
        longitude: -122.446934, latitude: 37.770008,
        photos: [{
            id: 'haight-1969', date: '1969', credit: 'Paul Dober', license: 'CC BY 3.0',
            source: commons + '1969,_the_year_after..._-_panoramio.jpg',
            description: 'Ashbury sits above Haight on a slender post. Both block arrows point right.',
            reconstruction: 'The capped post approximates the support hidden behind the signs.',
            design: {
                kind: 'street', city: 'sf', wear: .29, mount: 'cap', angle: 'first',
                first: { name: 'Ashbury', era: 'highway', block: '600', arrow: 'right' },
                second: { name: 'Haight', era: 'same', block: '1500', arrow: 'right' },
            },
        }, {
            id: 'haight-2003', date: '2003', credit: 'Nancy', license: 'CC BY-SA 4.0',
            source: commons + 'Junction_of_Haight_and_Ashbury.jpg',
            description: 'Steel bands hold the signs on opposite sides of a much wider pole. The 1500 arrow points left.',
            reconstruction: 'The pair keeps the directions and block numbers. The brackets are simplified.',
            design: haightCorner,
        }],
    },
    {
        name: 'Scott & O’Farrell', neighborhood: 'Western Addition', aliases: 'Scott St O’Farrell St Fillmore',
        longitude: -122.437633, latitude: 37.782663,
        photos: [{
            id: 'scott-1952', date: '1952', credit: 'OpenSFHistory · wnp28.2826 via Fog City Type',
            source: guide, external: fieldPhoto + '1618265372487-JWVYNAB8CSCRZLTM0CES/scott+ofarrell.png',
            description: 'The 1400 and 2000 arrows sit on their own little plates above the raised names.',
            reconstruction: 'The cap and enamel profiles follow this detail. The utility pole behind them is omitted.',
            design: scottCorner,
        }],
    },
    {
        name: 'Coso & Montezuma', neighborhood: 'Bernal Heights', aliases: 'Coso Ave Montezuma St Mission',
        longitude: -122.41764, latitude: 37.745882,
        photos: [{
            id: 'coso-1940s', date: '1940s', credit: 'OpenSFHistory · wnp27.1201 via Fog City Type',
            source: guide, external: fieldPhoto + '1618260192053-QG7XRLDUG17RCZZAR77W/wnp27.1201.jpg',
            description: 'Two dark blades cross high above the curb. Neither street has a number plate.',
            reconstruction: 'The blue comes from the enamel style documented in the field guide. The photo is black and white.',
            design: {
                kind: 'street', city: 'sf', wear: .45, mount: 'cap', angle: 'balanced',
                first: { name: 'Coso Ave.', era: 'blue', block: '', arrow: 'right' },
                second: { name: 'Montezuma St.', era: 'same', block: '', arrow: 'right' },
            },
        }],
    },
    {
        name: 'Lombard & Hyde', neighborhood: 'Russian Hill', aliases: 'Lombard St Hyde St',
        longitude: -122.419614, latitude: 37.801995,
        photos: [{
            id: 'lombard-hyde', date: '2022', credit: 'Benoît Prieur', license: 'CC0',
            source: commons + 'Lombard_and_Hyde_Streets_signs_(San_Francisco)_July_2022.jpg',
            description: 'At the top of the crooked block, the lowercase letters sit below the 1100 and 2300 arrows.',
            reconstruction: 'The pair omits the back of a third sign above Hyde.',
            design: {
                kind: 'street', city: 'sf', wear: .1, mount: 'bands', angle: 'balanced',
                first: { name: 'Hyde', era: 'modern', block: '2300', arrow: 'right' },
                second: { name: 'Lombard', era: 'same', block: '1100', arrow: 'right' },
            },
        }],
    },
    {
        name: 'Lombard & Leavenworth', neighborhood: 'Russian Hill', aliases: 'Lombard St Leavenworth St',
        longitude: -122.417966, latitude: 37.802201,
        photos: [{
            id: 'lombard-leavenworth', date: '2014', credit: 'Alex Hendricks', license: 'CC BY-SA 4.0',
            source: commons + 'Lombard_Street_Sign.jpg',
            description: 'Downhill from Hyde, the 1000 block blade spells Lombard entirely in capitals.',
            reconstruction: 'Only the photographed Lombard blade and its arrow are included.',
            design: { kind: 'street', city: 'sf', name: 'Lombard', era: 'aluminum', block: '1000', arrow: 'right', wear: .27 },
        }],
    },
    {
        name: 'Jack Kerouac Alley & Grant', neighborhood: 'Chinatown', formerName: 'Adler Place',
        aliases: 'Adler Alley Grant Ave North Beach', longitude: -122.406945, latitude: 37.797469,
        photos: [{
            id: 'kerouac-grant', date: '2022', credit: 'Benoît Prieur', license: 'CC0',
            source: commons + 'Jack_Kerouac_Alley_Sign_(July_2022).JPG',
            description: 'At the Grant Avenue end, the left arrow points into the alley. The block reads 000.',
            reconstruction: 'The copy preserves all three zeroes and the short name printed on the blade.',
            design: { kind: 'street', city: 'sf', name: 'Jack Kerouac', era: 'modern', block: '000', arrow: 'left', wear: .14 },
        }],
    },
    {
        name: 'Jack Kerouac Alley & Columbus', neighborhood: 'North Beach', formerName: 'Adler Place',
        aliases: 'Adler Alley Columbus Ave Chinatown', longitude: -122.406226, latitude: 37.797559,
        photos: [{
            id: 'kerouac-columbus', date: '2017', credit: 'Beyond My Ken', license: 'CC BY-SA 4.0',
            source: commons + '2017_Jack_Kerouac_Alley_street_sign.jpg',
            description: 'The former name, Adler, is still legible below Jack Kerouac near the Columbus Avenue end.',
            reconstruction: 'The single blade uses the main lettering. The small Adler line, sticker and END plate are omitted.',
            design: { kind: 'street', city: 'sf', name: 'Jack Kerouac', era: 'aluminum', block: '', arrow: 'right', wear: .38 },
        }],
    },
    {
        name: 'Clay & Grant', neighborhood: 'Chinatown', aliases: 'Clay St Grant Ave',
        longitude: -122.406305, latitude: 37.794264,
        photos: [{
            id: 'clay-grant', date: '1994', credit: 'Matthias Nonnenmacher', license: 'CC BY-SA 4.0',
            source: commons + 'San_Francisco_Chinatown_Clay_Grant_s_PICT0027_19941009.jpg',
            description: 'Looking south along Grant, a second plate carries the Chinese name below Clay.',
            reconstruction: 'The editor reproduces only the upper, English-language blade.',
            design: { kind: 'street', city: 'sf', name: 'Clay', era: 'aluminum', block: '', arrow: 'right', wear: .24 },
        }],
    },
    {
        name: 'Paris & France', neighborhood: 'Excelsior', aliases: 'Paris St France Ave',
        longitude: -122.436756, latitude: 37.719269,
        photos: [{
            id: 'paris-france', date: '2013', credit: '巫迪文', license: 'CC BY 3.0',
            source: commons + 'Paris_&_France_street_sign_in_San_Fransisco.jpg',
            description: 'The 600 block points right above Paris. The 200 block points left above France.',
            reconstruction: 'The model uses a similar pointed cap and leaves out the tiny service markings.',
            design: {
                kind: 'street', city: 'sf', wear: .18, mount: 'cap', angle: 'first',
                first: { name: 'Paris', era: 'aluminum', block: '600', arrow: 'right' },
                second: { name: 'France', era: 'same', block: '200', arrow: 'left' },
            },
        }],
    },
];
