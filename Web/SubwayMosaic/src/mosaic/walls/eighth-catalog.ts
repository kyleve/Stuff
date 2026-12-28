const commons = 'https://commons.wikimedia.org/wiki/File:';

export const eighthWalls = {
    overlookArch: { title: '190 St · Recess', badge: '190', glaze: '#cbcdcf', photo: commons + '190th_Street_IND_Eighth_Avenue_1.JPG' },
    heightsExit: { title: '181 St · Exit bays', badge: '181', glaze: '#dcd9d2', photo: commons + '181_St_IND_SB_platform_jeh.jpg' },
    fortWashington: { title: '181 St · Arch', badge: '181', glaze: '#e6e4dd', photo: commons + 'IND_181st_Street_Mosaic_Name_Tablet.jpg' },
    overlook: { title: '190 St · Overlook Terrace', badge: '190', glaze: '#ddd7ca', photo: commons + '190th_Street_IND_Eighth_Avenue_3.JPG' },
    dyckman: { title: 'Dyckman St · 200', badge: '200', glaze: '#e3ded1', photo: commons + 'Dyckman–200th_St_IND_td_(2019-04-27)_01.jpg' },
};

export type EighthWall = keyof typeof eighthWalls;

export function isEighthWall(key: string): key is EighthWall {
    return Object.hasOwn(eighthWalls, key);
}
