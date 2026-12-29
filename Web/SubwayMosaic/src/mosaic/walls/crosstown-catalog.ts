import { indSquare } from './geometry.ts';
import { band, polishedBand } from './band.ts';

const court = { ...polishedBand, glaze: '#d0ccb9', edge: '#131316', surface: 'track' } as const;
const alst = { ...court, glaze: '#e6e3e1', edge: '#151e25' };

const hunter = { tubeHeight: 4.1, edge: '#121419', glaze: '#f5f1ec', surface: 'track' } as const;
const twins = { left: 'GREENPT', right: 'GREENPT', gap: 1 };
const nassau = { ...hunter, glaze: '#d4cdbf', tubeHeight: 4.5 };

// At Greenpoint and Nassau the small inscriptions touch the
// black border with no white course between them.
const posters = {
    ...hunter, gap: 0, sides: 7, tubeHeight: 3.7, repeat: { columns: 21, panel: 'posters' },
} as const;

const flushingSides = { columns: 28, group: 'sides', name: 'FLUSHING', first: 19 } as const;
const classonLeft = { columns: 27, group: 'left', name: 'CLASSON', first: 22.5 } as const;

const myrtle = { ...hunter, glaze: '#e7dcd9', edge: '#2e6864', beside: 0, endGap: 1, sides: 4 } as const;

function hangingTubes(height: number, period: number, offset: number) {
    return {
        kind: 'tubes' as const, height: height * indSquare, period: period * indSquare,
        offset: offset * indSquare, gap: 1.6 * indSquare, radius: .54 * indSquare,
    };
}

export const crosstownWalls = {
    courtTrack: {
        ...band('Court Sq · Track wall', 'Court_Square_NYC_Subway_IND_Crosstown_Line_Tiles.jpg', '#354c3e', 2, {
            ...court, repeat: { columns: 22 }, sides: 2, tubeHeight: 2.83,
            reflection: { target: 'band', center: -.65, spread: 7.8, slope: -.015 },
        }),
        illumination: {
            ambient: .68,
            key: { x: -2, y: -.6, spreadX: 13, spreadY: 3, color: [.31, .31, .34] },
            fill: { x: 6, y: -3.6, spreadX: 5, spreadY: 2.7, color: [.14, .16, .16] },
        } as const,
    },
    vanAlst: band('21 St · Stepped tile', 'IND_Crosstown_21st_Street-Van_Alst_Tile_Caption.jpg', '#235049', 2, {
        ...alst, tubeHeight: 3.08,
        reflection: { target: 'band', center: 3.15, spread: 1.98, slope: -.55 },
        step: { direction: 'up', after: -2, stagger: 2 },
    }),
    vanAlstTrack: band('21 St · Across the tracks', 'https://www.nycsubway.org/perl/show?933', '#143a32', 2, {
        ...alst, sides: 18, below: 4, repeat: { columns: 14 }, tubeHeight: 3.46,
        reflection: { target: 'band', center: 7, spread: 16, slope: -.022 },
    }),
    greenpointCaption: band('Greenpoint Av · Poster boards', 'https://www.nycsubway.org/perl/show?914', '#40675c', 2, {
        ...posters, glaze: '#fff7f6', edge: '#140c1b',
    }),
    greenpointPlatform: {
        ...band('Greenpoint Av · North end', 'IND_Crosstown_Greenpoint_Avenue_Mosaic.jpg', '#28612a', 2, hunter),
        reflection: {
            target: 'platform' as const, main: { course: 2.97, power: .82, slope: -.012 },
            second: { course: .94, power: .57, span: { center: .8, radius: 5.6 } },
        },
        illumination: {
            ambient: .151,
            key: { x: -3, y: -4.6, spreadX: 26, spreadY: 4.37, color: [.227, .165, .092] },
            fill: { x: 1, y: 3.45, spreadX: 18, spreadY: 2.16, color: [.79, .98, 1.32] },
        } as const,
    },
    greenpointExit: {
        ...band('Greenpoint Av · Platform exits', 'Greenpoint_Avenue_-_Queens_Bound_Platform.jpg', '#194431', 2, {
            ...hunter, sides: 2, tubeHeight: 4.2, glaze: '#e5ded6',
        }),
        reflection: { target: 'platform' as const, main: { course: 1.47, power: .97, slope: .014 } },
    },
    greenpointBench: {
        ...band('Greenpoint Av · Wood bench', 'https://www.nycsubway.org/perl/show?97213', '#213f1c', 2, {
            ...hunter, glaze: '#e3d6ab', gap: 2, step: { before: 1, direction: 'down', stagger: 3 },
            base: { kind: 'platform', courses: 12, bench: { offset: -1, finish: 'dark' } }, repeat: twins,
            vault: { height: 6.55, span: 14.5, offset: -.7, finish: 'amber' }, above: 9.6,
        }),
        reflection: {
            target: 'platform' as const,
            main: { course: -1.12, power: 2.85, slope: -.003, span: { center: -.35, separation: 21, radius: 10 } },
            second: { course: .35, power: 2.04, span: { center: -.75, separation: 26, radius: 8.7 } },
        },
        illumination: {
            ambient: .245,
            key: { x: -5, y: -4, spreadX: 19, spreadY: 6, color: [.29, .27, .135] },
            fill: { x: 9, y: 3.5, spreadX: 16, spreadY: 9, color: [.33, .32, .21] },
        } as const,
    },
    greenpointPair: {
        ...band('Greenpoint Av · Twin captions', 'https://www.nycsubway.org/perl/show?122265', '#43695e', 2, {
            ...hunter, glaze: '#ccc9bd', edge: '#242733', base: { kind: 'platform', courses: 12 }, repeat: twins,
        }),
        reflection: {
            target: 'platform' as const, main: { course: -1.14, power: 2.62, slope: .009 },
            second: { course: .42, power: 2.16 },
        },
        illumination: {
            ambient: .46,
            key: { x: -7, y: -4, spreadX: 24, spreadY: 6, color: [.235, .26, .32] },
            fill: { x: 8, y: 2.5, spreadX: 16, spreadY: 9, color: [.18, .21, .24] },
        } as const,
    },
    nassauCaption: band('Nassau Av · Poster boards', 'https://www.nycsubway.org/perl/show?925', '#537970', 2, {
        ...posters, glaze: '#fef5f4', edge: '#160d22',
    }),
    nassauPlatform: {
        ...band('Nassau Av · Name tablet', 'Nassau_Avenue_Station_Mosaic_Tile.jpg', '#2c4c35', 2, { ...nassau, glaze: '#e8dcca' }),
        reflection: { target: 'platform' as const, main: { course: 1.25, power: 1.08, slope: -.012 } },
    },
    nassauStep: {
        ...band('Nassau Av · Stepped tile', 'https://www.nycsubway.org/perl/show?161613', '#172e19', 2, {
            ...nassau, sides: 6, gap: 2, step: { before: 3, direction: 'down', stagger: 2 },
        }),
        reflection: {
            target: 'platform' as const, main: { course: 1, power: 1.68, slope: .014 },
            second: { course: 3.43, power: .57 },
        },
    },
    metropolitanEarly: {
        ...band('Metropolitan Av · 1999', 'https://www.nycsubway.org/perl/show?919', '#82a892', 2, {
            ...hunter, sides: 8, tubeHeight: 4.55, glaze: '#efeaea', step: { direction: 'up', after: 3, stagger: 2 },
        }),
        reflection: { target: 'platform' as const, main: { course: .95, power: 1, slope: .004 } },
        illumination: {
            ambient: .27,
            key: { x: -10, y: .5, spreadX: 13, spreadY: 10, color: [.94, .98, 1.25] },
            fill: { x: 10, y: -1, spreadX: 7, spreadY: 5, color: [.29, .27, .18] },
        } as const,
    },
    metropolitanNorth: {
        ...band('Metropolitan Av · Northbound', 'IND_Crosstown_Metropolitan_Avenue_Northbound_Platform.jpg', '#413e28', 2, {
            ...hunter, sides: 4, glaze: '#f9eae2', step: { direction: 'up', after: 0, stagger: 2 },
        }),
        reflection: {
            target: 'platform' as const,
            main: { course: -.42, power: 2.05, span: { center: -.7, separation: 20, radius: 9.4 } },
        },
        illumination: {
            ambient: .23,
            key: { x: -2, y: 2.8, spreadX: 19, spreadY: 3.25, color: [.88, .81, .82] },
            fill: { x: 1, y: -3.6, spreadX: 16, spreadY: 2.12, color: [.54, .51, .48] },
        } as const,
    },
    metropolitanTubes: {
        ...band('Metropolitan Av · Platform lights', 'https://www.nycsubway.org/perl/show?85986', '#384d26', 2, {
            ...hunter, step: { direction: 'down', before: 5, stagger: 2 }, gap: 2,
            sides: 6, tubeHeight: 5.05, glaze: '#eee6cd', base: { kind: 'platform', courses: 10 },
        }),
        fixture: {
            kind: 'tubes' as const, height: 5.8 * indSquare, period: 28 * indSquare,
            gap: 8.48 * indSquare, offset: -1.2 * indSquare, radius: .135 * indSquare,
        },
        reflection: {
            target: 'platform' as const,
            main: { course: -2.85, power: .94, span: { center: .2, separation: 21, radius: 6.8 } },
        },
        illumination: {
            ambient: .2,
            key: { x: -7, y: 3.2, spreadX: 16, spreadY: 5, color: [.48, .51, .5] },
            fill: { x: 7, y: 5, spreadX: 13, spreadY: 5, color: [.43, .47, .45] },
        } as const,
    },
    broadwayEarly: {
        ...band('Broadway · 1999', 'https://www.nycsubway.org/perl/show?888', '#587b66', 2, {
            ...hunter, glaze: '#eff1f5', sides: 7, step: { direction: 'up', before: 6, stagger: 2 },
        }),
        illumination: {
            ambient: .26,
            key: { x: 2, y: 3.3, spreadX: 10, spreadY: 9, color: [.68, .76, .91] },
            fill: { x: 11, y: -1, spreadX: 7, spreadY: 8, color: [.28, .25, .24] },
        } as const,
    },
    broadwayPipe: {
        ...band('Broadway · Platform pipe', 'IND_Crosstown_Broadway_Mosaic.jpg', '#5b9670', 2, {
            ...hunter, sides: 2, glaze: '#f7f2ee', edge: '#24303a', tubeHeight: 4.45,
        }),
        reflection: {
            target: 'platform' as const, main: { course: 1.33, power: .75, slope: -.024 },
            second: { course: 2.1, power: .65, slope: -.022 },
        },
    },
    broadwayFrames: {
        ...band('Broadway · Inset panels', 'Broadway_Brodaway_IND_Crosstown.jpg', '#6e8856', 2, {
            ...hunter, sides: 28, glaze: '#e1dfd4', tubeHeight: 4.6,
            repeat: { columns: 27, panel: 'inset', neighbor: { text: 'BROADWAY', pattern: 'all' } },
        }),
        reflection: {
            target: 'platform' as const, main: { course: 2.69, power: .84 }, second: { course: 4.79, power: .98 },
        },
        illumination: {
            ambient: .21,
            key: { x: 10, y: 6.3, spreadX: 17, spreadY: 10, color: [.26, .24, .17] },
            fill: { x: -9, y: 3, spreadX: 17, spreadY: 10, color: [.24, .24, .19] },
        } as const,
    },
    flushingName: {
        ...band('Flushing Av · Name tablet', 'Flushing_Avenue_Station_Mosaic_Tile.jpg', '#728265', 2, {
            ...hunter, edge: '#305746', glaze: '#e9ddd6', sides: 2, below: 4, repeat: flushingSides,
            vault: { height: 5.55, span: 14, offset: -.8, finish: 'cream' },
        }),
        reflection: {
            target: 'platform' as const, polishedLetters: true,
            main: { course: 2.52, power: .39, slope: -.017, span: { center: -4, radius: 12, separation: 18 } },
            second: { course: 3.74, power: .22, slope: .017 },
        },
    },
    flushingStep: {
        ...band('Flushing Av · 1999', 'https://www.nycsubway.org/perl/show?904', '#748372', 2, {
            ...hunter, sides: 8, edge: '#202f3a', glaze: '#f8eeef', repeat: flushingSides,
            vault: { height: 6.1, span: 14, offset: 1.1, finish: 'concrete' }, above: 8.65,
            step: { after: 2, direction: 'up', stagger: 2 },
        }),
        reflection: {
            target: 'platform' as const, main: { course: 1.65, power: .34, slope: -.013 },
        },
        illumination: {
            ambient: .083,
            key: { x: 11.5, y: 1.2, spreadX: 7.1, spreadY: 7, color: [.8, .86, 1.21] },
            fill: { x: .6, y: 2.5, spreadX: 7.2, spreadY: 6, color: [.37, .29, .213] },
        } as const,
    },
    flushingBench: {
        ...band('Flushing Av · Queens-bound', 'Flushing_Avenue_-_Queens_Bound_Platform.jpg', '#546043', 2, {
            ...hunter, edge: '#547469', glaze: '#e5ded2', sides: 2, repeat: flushingSides,
            base: { kind: 'platform', courses: 13, bench: { offset: -9, finish: 'worn' } },
            vault: { height: 5.54, span: 14, offset: 4, finish: 'cream' },
        }),
        reflection: {
            target: 'platform' as const, main: { course: 3.56, power: 3.3, slope: -.008 },
            second: { course: 5.21, power: .78, span: { center: -16, radius: 13 } },
        },
        illumination: {
            ambient: .385,
            key: { x: 5, y: 3.4, spreadX: 11, spreadY: 5.5, color: [.465, .483, .5] },
            fill: { x: -8, y: 2.7, spreadX: 14, spreadY: 4.5, color: [.273, .285, .27] },
        } as const,
    },
    flushingBoards: {
        ...band('Flushing Av · Poster boards', 'https://www.nycsubway.org/perl/show?24269', '#92a359', 2, {
            ...hunter, sides: 33, edge: '#335e4a', tubeHeight: 3.7, glaze: '#f1ebdb',
            repeat: { columns: 28, group: 'row' },
        }),
        reflection: {
            target: 'platform' as const, main: { course: 1.96, power: 2.36, slope: .008 },
        },
    },
    willoughby: {
        ...band('Myrtle–Willoughby · Left exit', 'IND_Crosstown_Myrtle-Willoughby_Avenues_Mosaic.jpg', '#779483', 2, myrtle),
        reflection: {
            target: 'platform' as const, diffuserHeight: 7.7,
            main: { course: .68, power: .84, slope: .007, span: { center: .2, radius: 12.1 } },
            second: { course: 1.62, power: .52, span: { center: 10.7, radius: 6.9 } },
        },
        illumination: {
            ambient: .376,
            key: { x: -6, y: -.3, spreadX: 11, spreadY: 2.36, color: [.55, .74, .48] },
            fill: { x: 6.6, y: .65, spreadX: 11, spreadY: 3.8, color: [.47, .43, .67] },
        } as const,
    },
    myrtleExit: {
        ...band('Myrtle–Willoughby · Southbound', 'IND_Crosstown_Myrtle-Willougby_Avenues_Southbound_Platform.jpg', '#979e7a', 2, {
            ...myrtle, beside: -1, edge: '#457363', glaze: '#e1c9be', sides: 12,
            step: { direction: 'down', before: 10, stagger: 2 },
            vault: { height: 3.62, span: 14, offset: -.9, finish: 'cream', tray: { height: 2.41, drop: 1.44 } }, above: 5.8,
        }),
        reflection: {
            target: 'platform' as const, diffuserHeight: 7.7,
            main: { course: 1, power: .53, span: { center: 8, radius: 9 } },
            second: { course: .58, power: .37, span: { center: -6, radius: 8 } },
        },
        illumination: {
            ambient: .28,
            key: { x: -6, y: .2, spreadX: 13, spreadY: 3.49, color: [.84, .6, .57] },
            fill: { x: 8.2, y: 1.76, spreadX: 10, spreadY: 5.4, color: [.4, .38, .42] },
        } as const,
    },
    willoughbyNorth: {
        ...band('Myrtle–Willoughby · Queens-bound', 'Myrtle–Willoughby_Avenues_-_Queens_Bound_Platform.jpg', '#91ae8e', 2, {
            ...myrtle, glaze: '#fffbee', edge: '#457566', sides: 3,
        }),
        reflection: {
            target: 'platform' as const, diffuserHeight: 7.7,
            main: { course: 3.27, power: .96, slope: -.012 },
            second: { course: 4.04, power: .48, span: { center: -4, radius: 12 } },
        },
    },
    willoughbyShadow: {
        ...band('Myrtle–Willoughby · Under the channel', 'Myrtle_Willoughby_Avenue_Mosaic_Tile.jpg', '#808660', 2, {
            ...myrtle, sides: 3, edge: '#304d43', glaze: '#eedfd4', above: 5.45,
            vault: { height: 3.3, span: 14, offset: 2, finish: 'cream', tray: { height: 1.87, drop: 2.91 } },
        }),
        reflection: {
            target: 'platform' as const, diffuserHeight: 4.38,
            main: { course: 3.76, power: 1.5, span: { center: -13, radius: 11 } },
            second: { course: 3.55, power: .43, span: { center: 0, radius: 16 } },
        },
        illumination: {
            ambient: .16,
            key: { x: -4, y: 3.3, spreadX: 15, spreadY: 3.47, color: [.84, .79, .75] },
            fill: { x: 7.5, y: 2.77, spreadX: 13, spreadY: 3.1, color: [.42, .48, .39] },
        } as const,
    },
    bedfordRecess: {
        ...band('Bedford–Nostrand · Track recess', 'Bedford_Nostrand_Avenue_Station.jpg', '#939c88', 2, {
            glaze: '#d2cac6', edge: '#5d7472', above: 8, sides: 29, surface: 'track', tubeHeight: 4.56,
            vault: { height: 10.3, span: 14, offset: -2, finish: 'iron' },
            repeat: { columns: 27, neighbor: { text: 'NOSTRAND', pattern: 'alternate' } },
            base: { kind: 'track', offset: 3.5, columns: 9, interval: 41, plates: 'patched', skirt: '#1c1c20' },
        }),
        reflection: {
            target: 'platform' as const, diffuserHeight: 1.78,
            main: { course: -4.66, power: .96, slope: .003, span: { center: 4, radius: 22, separation: 28 } },
            second: { course: -4.29, power: .37, span: { center: 0, radius: 28 } },
        },
        illumination: {
            ambient: .434,
            key: { x: -6, y: 6.5, spreadX: 45, spreadY: 8.3, color: [.429, .383, .373] },
            fill: { x: 13, y: 3.1, spreadX: 20, spreadY: 6, color: [.132, .121, .127] },
        } as const,
    },
    nostrandRecess: {
        ...band('Bedford–Nostrand · 1999', 'https://www.nycsubway.org/perl/show?881', '#c1c7c3', 2, {
            ...polishedBand, glaze: '#ebe5ef', edge: '#809392', above: 12, sides: 29, surface: 'track',
            tubeHeight: 3.59, reflection: { target: 'band', center: 22, spread: 17, slope: .016 },
            repeat: { columns: 27, neighbor: { text: 'BEDFORD', pattern: 'alternate' } },
            base: { kind: 'track', offset: -10.5, columns: 9, interval: 41, plates: 'alternate', skirt: '#2f1a28' },
            vault: { height: 10.3, span: 14, offset: -.2, finish: 'iron' },
        }),
        illumination: {
            ambient: .33,
            key: { x: -17, y: 3.5, spreadX: 17, spreadY: 11, color: [.58, .64, .817] },
            fill: { x: 9, y: .3, spreadX: 19, spreadY: 8.1, color: [.52, .44, .27] },
        } as const,
    },
    classonName: {
        ...band('Classon Av · Name tablet', 'Classon_Avenue_Station_Mosaic_Tile.jpg', '#697053', 2, {
            ...hunter, glaze: '#ebdacc', edge: '#334f40', sides: 2,
        }),
        reflection: {
            target: 'platform' as const, diffuserHeight: 2.62, polishedLetters: true,
            main: { course: 2.44, power: .63, slope: -.016 },
            second: { course: 2.39, power: .21, span: { center: 1.67, radius: 11, separation: 19 } },
        },
    },
    classonEarly: {
        ...band('Classon Av · 1999', 'https://www.nycsubway.org/perl/show?897', '#72887d', 2, {
            ...hunter, glaze: '#f5f2f7', edge: '#1e3c45', above: 8.2, sides: 6, repeat: classonLeft,
            vault: { height: 5.6, span: 14, offset: -.9, finish: 'concrete' },
        }),
        reflection: {
            target: 'platform' as const,
            main: { course: .61, power: 1.36, slope: -.009, span: { center: -16.5, radius: 8 } },
        },
        illumination: {
            ambient: .086,
            key: { x: -6, y: 3.1, spreadX: 7.7, spreadY: 7.6, color: [.32, .275, .249] },
            fill: { x: 12.3, y: .4, spreadX: 8.46, spreadY: 10, color: [1.64, 1.94, 2.38] },
        } as const,
    },
    classonBench: {
        ...band('Classon Av · Bench bay', 'https://www.nycsubway.org/perl/show?100314', '#797d54', 2, {
            ...hunter, glaze: '#e7cec1', edge: '#454e43', sides: 3, above: 7.3,
            vault: { height: 5.47, span: 14, offset: -1.52, finish: 'cream' },
            base: { kind: 'platform', courses: 11, bench: { offset: .8, finish: 'dark' } },
        }),
        reflection: {
            target: 'platform' as const, polishedLetters: true,
            main: { course: .18, power: .85, span: { center: 0, separation: 24, radius: 10 } },
            second: { course: 1.22, power: .32, span: { center: -.2, radius: 10.7 } },
        },
        illumination: {
            ambient: .192,
            key: { x: -8, y: 2.6, spreadX: 10, spreadY: 6.6, color: [.43, .31, .28] },
            fill: { x: 8.2, y: .1, spreadX: 12, spreadY: 7.8, color: [.21, .13, .16] },
        } as const,
    },
    classonBoards: {
        ...band('Classon Av · Poster boards', 'Classon_Av_IND_SB_plat_jeh.jpg', '#908e54', 2, {
            ...hunter, sides: 32, above: 9.55, edge: '#556137', tubeHeight: 7.48, glaze: '#e2d1b3',
            repeat: { columns: 27, group: 'row' },
            vault: { height: 7.6, span: 14, offset: 6.85, finish: 'amber' },
        }),
        reflection: {
            target: 'platform' as const, tint: [1.14, 1.03, .83] as const,
            main: { course: .151, power: 3.87, slope: .012, span: { center: -.33, radius: 15.02 } },
            second: { course: .58, power: 4.28, slope: -.029, span: { center: 27.1, radius: 9.79 } },
        },
        illumination: {
            ambient: .164,
            key: { x: -7.2, y: -.28, spreadX: 27, spreadY: 7.2, color: [.371, .287, .13] },
            fill: { x: 27, y: -1.8, spreadX: 17, spreadY: 8, color: [.319, .24, .108] },
        } as const,
    },
    classonExit: {
        ...band('Classon Av · Queens-bound', 'Classon_Avenue_-_Queens_Bound_Platform.jpg', '#829a77', 2, {
            ...hunter, glaze: '#d9d6ce', edge: '#4c7c71', above: 9.15, sides: { left: 44, right: 4 },
            gap: 0, step: { direction: 'up', before: 39, stagger: 2 },
            repeat: { ...classonLeft, middle: 'covers' },
            repairs: [{ after: -9, fill: '#7e9f85', edge: '#203c27' }],
            vault: { height: 7.12, span: 14, offset: -4.1, finish: 'concrete', tray: { height: 6.4, drop: .5 } },
            base: { kind: 'platform', courses: 12 },
        }),
        reflection: {
            target: 'platform' as const, diffuserHeight: 2.8,
            main: { course: 2.52, power: 2.49, slope: .002 },
            second: { course: 6.91, power: 1.57, span: { center: 2, radius: 7.5 } },
        },
        illumination: {
            ambient: .449,
            key: { x: 1, y: 3, spreadX: 17, spreadY: 9, color: [.413, .442, .514] },
            fill: { x: -24, y: 1, spreadX: 22, spreadY: 9, color: [.29, .28, .27] },
        } as const,
    },
    classonStairs: {
        ...band('Classon Av · Stairs', 'From_the_F_Train_td_(2019-10-23)_06_-_Classon_Avenue.jpg', '#939779', 2, {
            ...hunter, edge: '#647f72', glaze: '#e6d9cb', above: 9.5, sides: { left: 5, right: 15 },
            stop: { after: 3 }, repeat: classonLeft,
            vault: { height: 7.3, span: 14, offset: -7, finish: 'cream' },
            base: { kind: 'platform', courses: 12 },
        }),
        reflection: {
            target: 'platform' as const,
            main: { course: -.31, power: 2.34, slope: -.006, span: { center: 0, radius: 27 } },
        },
        illumination: {
            ambient: .275,
            key: { x: -6, y: .24, spreadX: 16, spreadY: 9, color: [.38, .354, .263] },
            fill: { x: 12.2, y: -5, spreadX: 6.6, spreadY: 5, color: [1.135, 1.04, 1.19] },
        } as const,
    },
    clintonName: {
        ...band('Clinton–Washington · Name tablet', 'Clinton–Washington_Avenues_IND_Crosstown_1297.JPG', '#72826e', 2, {
            ...hunter, edge: '#47716b', glaze: '#c6caca', above: 6.4, sides: 3,
            step: { direction: 'up', after: 0, stagger: 2 },
            vault: { height: 6.2, span: 14, offset: 3.4, finish: 'iron' },
            base: {
                kind: 'platform', courses: 10,
                stone: { sockets: { offset: -3, spacing: 14 }, step: { after: -1, direction: 'up' } },
            },
        }),
        reflection: {
            target: 'platform' as const, diffuserHeight: 1.24, polishedLetters: true,
            main: { course: -.46, power: 1.54, slope: -.006, span: { center: 1, radius: 14 } },
            second: { course: 2.34, power: .84, span: { center: -.7, radius: 9.8 } },
        },
        illumination: {
            ambient: .304,
            key: { x: -1, y: -.5, spreadX: 16, spreadY: 10, color: [.43, .46, .47] },
            fill: { x: -3, y: 3.1, spreadX: 11, spreadY: 6, color: [.093, .076, .067] },
        } as const,
    },
    clintonGlass: {
        ...band('Clinton–Washington · Close-up', 'https://www.nycsubway.org/perl/show?149913', '#635f39', 2, {
            ...hunter, edge: '#2d5449', glaze: '#f9e1e2', sides: 1,
        }),
        reflection: {
            target: 'platform' as const, diffuserHeight: 3.22, tint: [1.17, .887, 1.09] as const,
            main: { course: 1.32, power: 2.42, slope: -.008, span: { center: -2.6, radius: 19.9 } },
            second: { course: 1.87, power: 1.05, span: { center: -12.5, radius: 7.9 } },
        },
        illumination: {
            ambient: .394,
            key: { x: -9.6, y: 2.5, spreadX: 7.1, spreadY: 8, color: [.36, .294, .34] },
            fill: { x: 6.6, y: 1.6, spreadX: 7, spreadY: 9, color: [.72, .695, .692] },
        } as const,
    },
    clintonBench: {
        ...band('Clinton–Washington · Bench bay', 'Clinton_Washington_Crosstown_2_vc.jpg', '#869065', 2, {
            ...hunter, edge: '#5c6e5e', glaze: '#eee3cd', above: 14.8, sides: 7,
            step: { direction: 'down', after: 4, stagger: 3 },
            vault: { height: 10.28, span: 17.65, offset: .65, finish: 'concrete' },
            base: {
                kind: 'platform', courses: 10, bench: { offset: -4.5, finish: 'amber' },
                directory: { offset: 0, face: 'removed' },
                stone: { sockets: { offset: -3, spacing: 13.5 }, step: { direction: 'down', after: 4 } },
            },
        }),
        fixture: hangingTubes(5.68, 21, 7.55),
        reflection: {
            target: 'platform' as const, diffuserHeight: 1.3,
            main: { course: -.48, power: 1.82, slope: .007, span: { center: 0, radius: 11.5 } },
            second: { course: 2.51, power: .82, span: { center: 0, separation: 33, radius: 3.82 } },
        },
        illumination: {
            ambient: .772,
            key: { x: 2, y: 6.3, spreadX: 20, spreadY: 3.7, color: [.36, .373, .378] },
            fill: { x: -6.7, y: -8.2, spreadX: 14, spreadY: 6.1, color: [.175, .21, .36] },
        } as const,
    },
    clintonExit: {
        ...band('Clinton–Washington · Clinton Av', 'Clinton_Washington_Crosstown_3_vc.jpg', '#a3ab87', 2, {
            ...hunter, edge: '#738368', glaze: '#f9e8d2', above: 12.5, sides: 5,
            vault: { height: 10.35, span: 17.65, offset: -1.9, finish: 'concrete' },
            base: { kind: 'platform', courses: 10, stone: { sockets: { offset: -1.5, spacing: 14 } } },
        }),
        fixture: hangingTubes(6.86, 22.1, 8.42),
        reflection: {
            target: 'platform' as const, diffuserHeight: 1.6,
            main: { course: -.47, span: { center: 0, radius: 6.2, separation: 24 }, power: 1.33 },
            second: { course: -2.1, power: 1.21, span: { center: 0, radius: 6.7, separation: 26 } },
        },
    },
    clintonStairs: {
        ...band('Clinton–Washington · Stairs', 'https://www.nycsubway.org/perl/show?149911', '#747047', 2, {
            ...hunter, edge: '#494832', glaze: '#e9ceb9',
            stop: { after: 4 }, above: 8.1, sides: { left: 3, right: 14 },
            vault: { height: 6.35, span: 14, offset: 3.5, finish: 'cream' },
            base: { kind: 'platform', courses: 10, stone: { sockets: { offset: 3, spacing: 14 } } },
        }),
        reflection: {
            target: 'platform' as const, diffuserHeight: 1.4,
            main: { course: -2.36, power: 5.35, slope: -.121, span: { center: 6.75, radius: 7.2 } },
            second: { course: 1.51, power: 2.31, span: { center: 1.7, radius: 6.45 } },
        },
        illumination: {
            ambient: .683,
            key: { x: 12, y: -1.7, spreadX: 8.7, spreadY: 6.3, color: [.62, .593, .611] },
            fill: { x: -7.6, y: 8.38, spreadX: 17.4, spreadY: 5.7, color: [.51, .46, .47] },
        } as const,
    },
    clintonDirectory: {
        ...band('Clinton–Washington · Schools', 'https://www.nycsubway.org/perl/show?899', '#818578', 2, {
            ...hunter, edge: '#415660', glaze: '#e7e3e1', above: 10.7, sides: 4,
            step: { direction: 'down', after: 4, stagger: 3 },
            vault: { height: 6.1, span: 17.65, offset: 1, finish: 'concrete' },
            base: {
                kind: 'platform', courses: 10, bench: { offset: -4.8, finish: 'dark' },
                directory: { offset: -.84, face: {
                    left: ['CLINTON AV.', "ST. JOSEPH'S COLLEGE", 'BISHOP LOUGHLIN H.S.'],
                    // Retain the wide gaps in the shorter column.
                    right: ['WASHINGTON AV.', 'PRATT   INSTITUTE', 'ADELPHI  ACADEMY'],
                } },
                stone: { sockets: { offset: -3, spacing: 13.5 }, step: { direction: 'down', after: 4 } },
            },
        }),
        illumination: {
            ambient: .302,
            key: { x: -11.3, y: 4.6, spreadX: 8.2, spreadY: 9.2, color: [.421, .329, .204] },
            fill: { x: 12.3, y: -.27, spreadX: 10.6, spreadY: 8.4, color: [1.203, 1.343, 1.70] },
        } as const,
    },
    clintonCaption: {
        ...band('Clinton–Washington · Clinton', 'From_the_F_Train_td_(2019-10-23)_04_-_Clinton–Washington_Avenues.jpg', '#7f826d', 2, {
            ...hunter, edge: '#314e48', glaze: '#e0cfcb', sides: 4,
            repeat: { group: 'row', columns: 27.5, partner: { board: 'wide', text: 'WASHINGTON' } },
            base: { kind: 'platform', courses: 15, stone: { sockets: { offset: 7, spacing: 14 } } },
        }),
        reflection: {
            target: 'platform' as const,
            main: { course: -.319, power: 1.45, slope: .006, span: { center: 0, separation: 7.2, radius: 3.1 } },
            second: { course: -1.21, power: .178 },
        },
        illumination: {
            ambient: .298,
            key: { x: -2, y: 1.36, spreadX: 24, spreadY: 3.2, color: [.406, .413, .439] },
            fill: { x: .3, y: -3.2, spreadX: 9, spreadY: 1.53, color: [.16, .19, .223] },
        } as const,
    },
    washingtonCaption: {
        ...band('Clinton–Washington · Washington', 'From_the_F_Train_td_(2019-10-23)_05_-_Clinton–Washington_Avenues.jpg', '#707756', 2, {
            ...hunter, edge: '#314c40', glaze: '#bbaa98', above: 7.1,
            repeat: { group: 'row', columns: 27.5, partner: { board: 'narrow', text: 'CLINTON' } },
            base: { kind: 'platform', courses: 15, stone: { sockets: { offset: -6.5, spacing: 14 } } },
        }),
        reflection: {
            target: 'platform' as const,
            main: { course: -.64, power: 1.18, span: { center: -11.65, radius: 26 } },
            second: { course: -1.23, power: .153 },
        },
        illumination: {
            ambient: .32,
            key: { x: -12.4, y: 1.35, spreadX: 14.8, spreadY: 4.9, color: [.659, .608, .494] },
            fill: { x: 5.4, y: 1.4, spreadX: 7.7, spreadY: 6.6, color: [.143, .121, .311] },
        } as const,
    },
    fultonPortland: {
        ...band('Fulton St · Portland', 'IND_Crosstown_Fulton_Street_Mosaic_Name_Tablet.jpg', '#697f61', 2, {
            ...hunter, edge: '#385852', glaze: '#f3e2d6', sides: 1, tubeHeight: 4.56,
            repairs: [
                { after: -9, course: 0, count: 2, color: '#c4ab97' },
                { after: -10, course: 'bottom', count: 5, color: '#203f34' },
            ],
        }),
        reflection: {
            target: 'platform' as const, diffuserHeight: 1.38, polishedLetters: true,
            main: { course: .39, power: 1.22, span: { center: .3, radius: 18 } },
            second: { course: 1.6, power: 3.55, span: { center: -.12, radius: 1.9, separation: 17.25 } },
        },
        illumination: {
            ambient: .533,
            key: { x: .25, y: 2.52, spreadX: 18, spreadY: 3.35, color: [.422, .482, .494] },
            fill: { x: -1.7, y: -5.1, spreadX: 11, spreadY: 1.05, color: [.312, .345, .41] },
        } as const,
    },
    fultonBlue: {
        ...band('Fulton St · Low exit', 'Fulton_Street_Southbound_IND_Crosstown_Line_Platform,_December_2025.jpg', '#8b9884', 2, {
            ...hunter, edge: '#568080', glaze: '#e3d3c3', above: 6.2, sides: { left: 9, right: 3 },
            step: { direction: 'up', before: 4, stagger: 3 }, gap: 0,
        }),
        reflection: {
            target: 'platform' as const, diffuserHeight: 1.89,
            main: { course: 1.56, power: 10.55, slope: .013, span: { center: -11.41, radius: 7.84 } },
            second: {
                course: -.343, power: 8.88, slope: .098, span: { center: 5.58, radius: 9.74 },
                panelColor: [.422, .807, 1.04] as const,
            },
        },
        illumination: {
            ambient: .555,
            key: { x: 0, y: 4.39, spreadX: 20, spreadY: 4.9, color: [.58, .62, .655] },
            fill: { x: -8.9, y: -2.03, spreadX: 4.47, spreadY: 2.49, color: [.145, .185, .213] },
        } as const,
    },
    fultonPlain: {
        ...band('Fulton St · Name tablet', 'From_the_F_Train_td_(2019-10-23)_03_-_Fulton_Street.jpg', '#7b875b', 2, {
            ...hunter, edge: '#50634c', glaze: '#d7cfbc', above: 6.65, sides: 4,
            base: { kind: 'platform', courses: 10, stone: { sockets: { offset: .2, spacing: 13.9 } } },
        }),
        reflection: {
            target: 'platform' as const,
            main: { course: -.41, power: 1.53, slope: .011, span: { center: 2.68, radius: 8.8, separation: 21 } },
            second: { course: .45, power: .81, span: { center: -.49, radius: 14 } },
        },
        illumination: {
            ambient: .403,
            key: { x: -11.8, y: -.29, spreadX: 9, spreadY: 8.8, color: [.527, .642, .43] },
            fill: { x: 6.81, y: 5.8, spreadX: 9, spreadY: 6, color: [.438, .392, .369] },
        } as const,
    },
    fultonCovers: {
        ...band('Fulton St · Two captions', 'https://www.nycsubway.org/perl/show?911', '#678478', 2, {
            ...hunter, edge: '#203a51', glaze: '#e6e7eb', above: 8.65, sides: { left: 6, right: 24 },
            vault: { height: 5.16, span: 12.5, offset: -1.58, finish: 'concrete', rib: 'flush' },
            step: { direction: 'down', after: 15, stagger: 2 },
            repairs: [
                { before: 0, course: 'top', count: 2, color: '#0c0e26' },
                { before: 0, course: 'bottom', count: 2, color: '#10112e' },
                { before: 0, course: 0, count: 2, color: '#82979a' },
                { before: 0, course: 1, count: 2, color: '#82979a' },
            ],
            repeat: { gap: 15, covers: { center: 8.25, spacing: 14.5 } },
        }),
        illumination: {
            ambient: .039,
            key: { x: -5.25, y: 4.34, spreadX: 8.93, spreadY: 13.76, color: [1.002, 1.11, 1.441] },
            fill: { x: 12.01, y: 2.12, spreadX: 11.11, spreadY: 3.54, color: [.435, .362, .25] },
        } as const,
        reflection: {
            target: 'platform' as const, tint: [1.03, 1.06, .93] as const,
            main: { course: 1.24, power: 1.25, span: { center: 9.72, radius: 7.56 } },
            second: { course: 2.24, power: 1.75, span: { center: 24.36, radius: 10.65 } },
        },
    },
    fultonBench: {
        ...band('Fulton St · Queens-bound', 'Fulton_Street_-_Crosstown_Queens_Bound_Platform.jpg', '#899780', 2, {
            ...hunter, edge: '#477069', glaze: '#eeeae3', sides: { left: 6, right: 33 }, above: 8.4,
            step: { direction: 'down', after: 5, stagger: 3 },
            vault: { height: 5.64, span: 12.5, offset: 3.4, finish: 'concrete', rib: 'flush' },
            base: {
                kind: 'platform', courses: 12, stone: { sockets: { offset: -7.23, spacing: 14 } },
                bench: { offset: 10.4, finish: 'rubbed' },
            },
            repeat: { group: 'four', name: 'FULTON', first: 24, columns: 26.5, spacing: 21 },
        }),
        reflection: {
            target: 'platform' as const, diffuserHeight: 1.18, polishedLetters: true, tint: [1.07, 1.09, 1.12] as const,
            main: { course: 2.75, power: 3.52, slope: -.002, span: { center: 1, radius: 25 } },
            second: { course: 1.37, power: .427, span: { center: 16, radius: 11.9 } },
        },
        illumination: {
            ambient: .365,
            key: { x: -5.2, y: 5.61, spreadX: 12.13, spreadY: 7.32, color: [.61, .626, .59] },
            fill: { x: 18.74, y: 1.63, spreadX: 14.73, spreadY: 10.74, color: [.53, .593, .552] },
        } as const,
    },
};
