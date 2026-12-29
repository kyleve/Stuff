export const coelophysisPhoto = {
    source: 'https://www.amnh.org/explore/news-blogs/coelophysis-subway-display',
    photoUrl: 'https://www.amnh.org/var/ezflow_site/storage/images/media/amnh/images/coelophysis-cast/1995370-1-eng-US/coelophysis-cast_full_495.jpg',
};

function wall(name: string, glaze: string, file: string) {
    const photo = file.startsWith('https:') ? file : 'https://commons.wikimedia.org/wiki/File:' + file;
    return { title: '81 St · ' + name, glaze, photo };
}

export const museumWalls = {
    museum: {
        ...wall('Museum', '#fff8eb', '81_Street_wall_vc.jpg'), surface: 'satin',
        reflection: {
            target: 'platform', tint: [.97, .99, 1.08], nearTubeSeparation: .144,
            main: { course: 3.31, power: 3.43, slope: -.012, heightScale: .89 },
            second: { course: 3.68, power: .87, slope: -.008, span: { center: .19, radius: 8.66 } },
        },
        illumination: {
            ambient: .31,
            key: { x: -4.49, y: -.3, spreadX: 8.03, spreadY: 3.38, color: [.71, .67, .65] },
            fill: { x: 8.1, y: 3.01, spreadX: 6.31, spreadY: 5.8, color: [.69, .67, .64] },
            bounce: { x: .67, y: 5.93, spreadX: 9.68, spreadY: 3.54, color: [.32, .32, .34] },
        },
    },
    museumKiwi: {
        ...wall('Kiwi', '#ffefe2', 'For_Want_of_a_Nail_134.jpg'), surface: 'satin',
        vault: { height: 2.46, span: 14.39, offset: -.84, finish: 'cream' },
        reflection: {
            target: 'platform', nearTubeSeparation: .169, tint: [.98, 1, 1.11],
            main: { course: 3.07, power: 3.62, slope: -.009, span: { center: -1.73, radius: 8.83 } },
            second: { course: 3.32, power: 1.09, slope: .009, span: { center: .19, radius: 12.41 } },
        },
        illumination: {
            ambient: .41,
            key: { x: -3.18, y: -1.06, spreadX: 12.7, spreadY: 4.17, color: [.51, .48, .45] },
            fill: { x: 4.17, y: 8.27, spreadX: 14.51, spreadY: 6.73, color: [.63, .59, .55] },
            bounce: { x: -7.69, y: 9.76, spreadX: 7.91, spreadY: 4.42, color: [.24, .24, .21] },
        },
    },
    museumSalamanders: wall('Salamanders', '#eee5d3', 'For_Want_of_a_Nail_040.jpg'),
    museumQuail: wall('Quail', '#e7ded4', 'For_Want_of_a_Nail_074.jpg'),
    museumLizard: wall('Lizard', '#e9dbcf', 'For_Want_of_a_Nail_098.jpg'),
    museumCast: wall('Coelophysis', '#f1e9d8', coelophysisPhoto.source),
    museumBand: {
        badge: '81', ...wall('Blue band', '#fff6e3', '81st_Street_Museum_of_Natural_History_Mosaic_Tile_005.jpg'),
        surface: 'satin', base: { kind: 'platform', frame: 'caption' },
        vault: { height: 6.8, span: 14.35, offset: -.79, finish: 'cream', rib: 'flush' },
        reflection: {
            target: 'platform', tint: [1.04, 1, .96], nearTubeSeparation: .177,
            main: { course: 3.42, power: 2.57, slope: -.013, heightScale: .83 },
            second: { course: 3.12, power: .86, slope: .007, span: { center: -.19, radius: 12.73 } },
        },
        illumination: {
            ambient: .39,
            key: { x: -6.4, y: -.34, spreadX: 12, spreadY: 4.81, color: [.57, .52, .5] },
            fill: { x: 8.7, y: 1.6, spreadX: 9.15, spreadY: 6.61, color: [.44, .41, .38] },
            bounce: { x: 1.35, y: 9.24, spreadX: 16.3, spreadY: 6.42, color: [.62, .6, .54] },
        },
    },
} as const;

export type MuseumWall = keyof typeof museumWalls;

export function isMuseumWall(id: string): id is MuseumWall {
    return Object.hasOwn(museumWalls, id);
}
