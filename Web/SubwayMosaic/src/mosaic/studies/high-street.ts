import { study, subwayPhoto } from '../study.ts';
import { highLanding } from './high-landing.ts';
import { ind } from './ind.ts';

export const highStreet = [
    study('A40', 'High St · Purple band in 1999', subwayPhoto(748), ind('highBand', 'HIGH', {
        tablet: 'indHighStreet', wear: .16, gloss: .44, light: .34, grout: '#a292a0',
        colors: { field: '#110a21', letter: '#f9eff7' },
    }), 'Ten white squares separate the names. On the third black square, the crossbar of the G stops short of the center.'),
    study('A40', 'High St · Lamps in 2007', subwayPhoto(74756), ind('highTubes', 'HIGH', {
        tablet: 'indHighStreet', wear: .19, gloss: .40, light: .35, grout: '#827677',
        colors: { field: '#181421', letter: '#efe4de' },
    }), 'A lamp socket hangs above HIGH. Look for a little red notice below the next name and four holes to its right.'),
    study('A40', 'High St · Track bracket in 2009', subwayPhoto(97202), ind('highBracket', 'HIGH', {
        tablet: 'indHighStreet', wear: .16, gloss: .41, light: .27, grout: '#8b8168',
        colors: { field: '#100f13', letter: '#f9edcd' },
    }), 'A dark metal bracket projects just below the last H. Above the purple band a dark patch interrupts the row of white tiles.'),
    study('A40', 'High St · 819+00 in 2012', ['89', 'High_St_wall_vc.jpg'], ind('high819', 'HIGH', {
        tablet: 'indHighStreet', wear: .14, gloss: .4, light: .3, grout: '#756862',
        colors: { field: '#0e0b12', letter: '#f2e8da' },
    }), 'The yellow marker stands alone. Below it, four gray courses end above a heavy black pipe.'),
    study('A40', 'High St · Close-up in 2021', ['13', 'IND_High_Street_Tile_Caption.jpg'], ind('highClose', 'HIGH', {
        tablet: 'indHighStreet', wear: .09, gloss: .32, light: .28, grout: '#624d3e',
        colors: { field: '#090b09', letter: '#f0e8d9' },
    }), 'Look at the flared ends of the I, the short bar on the G and the two diagonal marks just left of the first H.'),
    study('A40', 'High St · 818+50 in 2024', ['e1', 'High_Street_Brooklyn_Bridge_Station_004.jpg'], ind('high818', 'HIGH', {
        tablet: 'indHighStreet', wear: .16, gloss: .38, light: .26, grout: '#887966',
        colors: { field: '#1c1819', letter: '#f3e4c7' },
    }), 'A deep blue plate hangs to the left of the yellow A3 marker. A fine brown streak runs along a joint below the lettering.'),
    study('A40', 'High St · 820+00 in 2026', ['76', 'High_Street_Brooklyn_Bridge_Station_014.jpg'], ind('high820', 'HIGH', {
        tablet: 'indHighStreet', wear: .11, gloss: .49, light: .32, grout: '#786e65',
        colors: { field: '#070610', letter: '#f6f6e6' },
    }), 'On this stretch the blue plate is brighter. A thin wire runs down the left edge of the yellow marker. Below the pipe, dark cables follow the curve of the wall.'),
    ...highLanding,
];
