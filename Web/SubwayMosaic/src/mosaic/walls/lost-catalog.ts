const commons = 'https://commons.wikimedia.org/wiki/File:';
const forgotten = 'https://forgotten-ny.com/wp-content/uploads/2012/01/';

export const lostWalls = {
    lostMott: {
        title: 'Mott Avenue', pitch: 4.5, square: false,
        photo: 'https://www.nycsubway.org/perl/show?7911',
    },
    lostCentral: {
        title: 'N.Y. Central Line', pitch: 8, square: false,
        photo: 'https://forgotten-ny.com/2020/04/new-york-central-mott-haven/',
    },
    lostPacific: {
        title: 'Pacific Street', pitch: 9, square: true,
        photo: commons + 'Pacific_Street_BMT_4th_Avenue_Mosaics_One.jpg',
    },
    lostHudson: {
        title: 'Hudson Tubes', pitch: 8, square: false,
        photo: 'https://tribecacitizen.com/2018/01/10/nosy-neighbor-what-are-the-hudson-tubes/',
    },
    lostVernon: {
        title: 'Vernon Avenue', pitch: 9, square: true,
        photo: forgotten + 'vernon.jpg',
    },
};

export type LostWall = keyof typeof lostWalls;
