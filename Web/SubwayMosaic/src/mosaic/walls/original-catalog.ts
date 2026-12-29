// The original IRT gallery at https://www.nytransitmuseum.org/subway-day/
// is in route order. The shuttle and Columbia references show later views.
const museum = 'https://www.nytransitmuseum.org/wp-content/uploads/2025/11/';
const subway = 'https://www.nycsubway.org/perl/show?';

export const originalWalls = {
    bridge1904: { title: 'Brooklyn Bridge', badge: 'BB', photo: museum + 'Browse-File-St001-1536x1300-1-1200x1016.webp' },
    worth1904: { title: 'Worth St', badge: 'W', photo: museum + 'Browse-File-St002-1536x1234-1-1200x964.webp' },
    canal1904: { title: 'Canal St · IRT', badge: 'C', photo: museum + 'Browse-File-St003-1536x1154-1-1200x902.webp' },
    spring1904: { title: 'Spring St · Lafayette St', badge: 'S', photo: museum + 'Browse-File-St006-1536x1223-1-1200x955.webp' },
    union1904: { title: 'Union Square', badge: '14', photo: museum + 'Browse-File-St007-1536x1191-1-1200x930.webp' },
    irt18: { title: '18 St', badge: '18', photo: museum + 'Browse-File-St008-1536x1205-1-1200x941.webp' },
    irt23: { title: '23 St · IRT', badge: '23', photo: museum + 'Browse-File-St009-1536x1205-1-1200x941.webp' },
    irt28: { title: '28 St', badge: '28', photo: museum + 'Browse-File-St010-1536x1198-1-1200x936.webp' },
    eagle: { title: '33 St', badge: '33', photo: museum + 'Browse-File-St011-1536x1230-1-1200x961.webp' },
    grand1904: { title: 'Grand Central', badge: 'GC', photo: subway + '88712' },
    times1904: { title: 'Times Square', badge: '42', photo: subway + '7914' },
    irt50: { title: '50 St · Broadway', badge: '50', photo: museum + 'Browse-File-St013-1536x1230-1-1200x961.webp' },
    columbus: { title: 'Columbus Circle', badge: '59', photo: subway + '7871' },
    irt66: { title: '66 St', badge: '66', photo: museum + 'Browse-File-St015-1536x1230-1-1200x961.webp' },
    irt79: { title: '79 St', badge: '79', photo: museum + 'Browse-File-St016-1-1536x1241-1-1200x970.webp' },
    irt86: { title: '86 St', badge: '86', photo: museum + 'Browse-File-St017-1536x1202-1-1200x939.webp' },
    irt91: { title: '91 St', badge: '91', photo: museum + 'Browse-File-St018-1536x1043-1-1200x815.webp' },
    irt96: { title: '96 St · Broadway', badge: '96', photo: museum + 'Browse-File-St019-1536x1190-1-1200x930.webp' },
    irt103: { title: '103 St · Broadway', badge: '103', photo: museum + 'R1S6B_1218.webp' },
    cathedral: { title: '110 St · Cathedral', badge: '110', photo: museum + 'Browse-File-St020-1536x1230-1-1200x961.webp' },
    columbia: { title: '116 St · Columbia', badge: '116', photo: subway + '7886' },
    irt137: { title: '137 St', badge: '137', photo: museum + 'R1S13_1237-1536x1199-1-1200x937.webp' },
    irt145: { title: '145 St · Broadway', badge: '145', photo: museum + 'R1S13_336C151-1536x1226-1-1200x958.webp' },
};

export type OriginalWall = keyof typeof originalWalls;
