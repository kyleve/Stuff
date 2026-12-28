import { band } from './band.ts';

export const canalWalls = {
    canalBlue: band('Canal St · Below the stripe', 'Canal_Street_Mosaic_Tile_001.jpg', '#2a2c40', 1, {
        rows: 1, edge: null, bandSurface: 'satin', glaze: '#ebdfc4', sides: 3, above: 3.7, below: 3,
        tubeHeight: 3.55, reflection: {
            target: 'platform', tint: [1, .929, .801],
            spot: { center: 3.03, course: 5.03, spreadX: 1.26, spreadY: .41, power: 3.18 },
            porcelain: { course: 5.58, power: 2.81, slope: -.014, span: { center: 2.51, radius: .57 } },
        },
        illumination: {
            ambient: .14,
            key: { x: 10.96, y: 4.81, spreadX: 6.42, spreadY: 3.96, color: [1.86, 2.03, 2.38] },
            fill: { x: -12.06, y: 4.22, spreadX: 7.25, spreadY: 4.14, color: [1.13, 1.06, 1] },
            bounce: { x: -.94, y: -5, spreadX: 8, spreadY: 2.87, color: [.16, .145, .081] },
        },
    }),
    canalExpress: band('Canal St · Express tracks', 'IND_Eighth_Canal_Street_Mosaic_Name_Tablet.jpg', '#14234a', 1, {
        rows: 3, beside: 0, edge: '#030203', bandSurface: 'glazed', glaze: '#e1e0dc',
        sides: 3, above: 3.6, below: 4, tubeHeight: 2.9, reflection: {
            target: 'platform', tint: [.78, .91, 1.15], diffuserHeight: 3.87,
            // The blue return at left reflects a pair of lamps. A much
            // narrower amber streak breaks over the white row below the S.
            main: {
                course: 5.56, power: .19, slope: -.021, span: { center: 5.68, radius: 8.5, separation: 12.67 },
                pairs: [{ top: [-15.96, .87], bottom: [-12.88, 1.17], separation: 1.01, power: .62 }],
            },
            second: {
                course: 7.32, power: 2.88, slope: -.13, span: { center: 7.72, radius: 1.51 },
                heightScale: .312, panelColor: [1.15, .49, .013],
            },
            glassSpots: [
                { center: -11.43, course: 2.22, spreadX: 1.62, spreadY: .81, power: .7 },
                { center: -5.49, course: .84, spreadX: .84, spreadY: .4, power: .47 },
                { center: -1.5, course: 1.52, spreadX: 1.92, spreadY: 1.27, power: .32, shape: 'strip' },
                { center: 2.67, course: 2.54, spreadX: 1.36, spreadY: .176, power: .58, shape: 'strip' },
            ],
        },
        illumination: {
            ambient: .55,
            key: { x: 2.12, y: 4.53, spreadX: 14, spreadY: 4.32, color: [.57, .55, .47] },
            fill: { x: -1.9, y: -4.55, spreadX: 11.2, spreadY: 3.92, color: [.19, .084, 0] },
        },
    }),
    canalUptown: band('Canal St · Uptown', 'https://www.nycsubway.org/perl/show?122210', '#211c30', 1, {
        rows: 1, edge: null, bandSurface: 'satin', glaze: '#e7dfd3', sides: 4, above: 4.5, below: 4,
        tubeHeight: 3.9, illumination: {
            ambient: .726,
            key: { x: 8.2, y: -1, spreadX: 9.98, spreadY: 13, color: [.18, .22, .25] },
            fill: { x: -4.6, y: 1.62, spreadX: 8, spreadY: 4.17, color: [.14, .12, .1] },
        },
        base: {
            kind: 'platform', frame: 'caption', courses: 6,
            stone: { height: 2.22, granite: '#827865' },
            view: { distance: 39, paving: '#655740' },
        },
    }),
};
