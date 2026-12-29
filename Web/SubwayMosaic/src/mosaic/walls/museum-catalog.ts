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
    museumKiwi: wall('Kiwi', '#eee2d7', 'For_Want_of_a_Nail_134.jpg'),
    museumSalamanders: wall('Salamanders', '#eee5d3', 'For_Want_of_a_Nail_040.jpg'),
    museumQuail: wall('Quail', '#e7ded4', 'For_Want_of_a_Nail_074.jpg'),
    museumLizard: wall('Lizard', '#e9dbcf', 'For_Want_of_a_Nail_098.jpg'),
    museumCast: wall('Coelophysis', '#f1e9d8', coelophysisPhoto.source),
    museumBand: wall('Blue band', '#efe9d9', '81st_Street_Museum_of_Natural_History_Mosaic_Tile_005.jpg'),
} as const;

export type MuseumWall = keyof typeof museumWalls;

export function isMuseumWall(id: string): id is MuseumWall {
    return Object.hasOwn(museumWalls, id);
}
