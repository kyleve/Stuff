export const coelophysisPhoto = {
    source: 'https://www.amnh.org/explore/news-blogs/coelophysis-subway-display',
    photoUrl: 'https://www.amnh.org/var/ezflow_site/storage/images/media/amnh/images/coelophysis-cast/1995370-1-eng-US/coelophysis-cast_full_495.jpg',
};

function wall(name: string, glaze: string, file: string) {
    const photo = file.startsWith('https:') ? file : 'https://commons.wikimedia.org/wiki/File:' + file;
    return { title: '81 St · ' + name, glaze, photo };
}

export const museumWalls = {
    museum: wall('Museum', '#efe9d9', '81_Street_wall_vc.jpg'),
    museumKiwi: wall('Kiwi', '#eee2d7', 'For_Want_of_a_Nail_134.jpg'),
    museumSalamanders: wall('Salamanders', '#eee5d3', 'For_Want_of_a_Nail_040.jpg'),
    museumQuail: wall('Quail', '#e7ded4', 'For_Want_of_a_Nail_074.jpg'),
    museumLizard: wall('Lizard', '#e9dbcf', 'For_Want_of_a_Nail_098.jpg'),
    museumCast: wall('Coelophysis', '#f1e9d8', coelophysisPhoto.source),
    museumBand: wall('Blue band', '#efe9d9', '81st_Street_Museum_of_Natural_History_Mosaic_Tile_005.jpg'),
};

export type MuseumWall = keyof typeof museumWalls;

export function isMuseumWall(id: string): id is MuseumWall {
    return Object.hasOwn(museumWalls, id);
}
