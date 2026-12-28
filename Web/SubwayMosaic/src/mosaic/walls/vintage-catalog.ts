const forgotten = 'https://forgotten-ny.com/';

// A wall polygon's elevation also identifies the surface at a given
// depth. The lighting pass needs the same values as the wall builder.
export const westEndGlass = .15, westEndReflection = .18;
export const woodsideSky = .1, woodsideBulb = 1.7;
export const lampOffset = 32, lampHeight = 17;

export const vintageWalls = {
    westEnd: {
        title: '50 St · West End', glaze: '#394034', tubeHeight: false,
        photo: forgotten + '2016/06/50th-street-el-platform-1949/',
    },
    bergen: {
        title: 'Bergen St · BERG’N', glaze: '#5c5361', depth: .8, tubeHeight: false,
        photo: forgotten + '2014/07/bergen-street-cobble-hill-prospect-heights/',
    },
    pier23: {
        title: '23 St · Painted pier',
        photo: forgotten + '2005/11/subway-style-subway-signage-and-lighting-highlights/',
    },
    westFourth: {
        title: 'West 4 St · Track column', glaze: '#393933', depth: .8, tubeHeight: false,
        photo: forgotten + '2021/05/4th-street-sign/',
    },
    continental: {
        title: 'Continental Av · Forest Hills', glaze: '#39322d', depth: .8, tubeHeight: false,
        photo: forgotten + '2024/07/continental-avenue/',
    },
    lexington59: {
        title: '59 St · Lexington Av', glaze: '#2c3232', depth: .8, tubeHeight: false, badge: 'LEX',
        photo: 'https://www.nytransitmuseum.org/vignelli/',
    },
    woodside: {
        title: '61 St · Woodside', glaze: '#82b1d7', depth: .5, tubeHeight: false, fixture: { kind: 'post' },
        photo: forgotten + '2001/05/reliquaries-of-the-rails-more-subway-odds-and-ends-featuring-ancient-platform-lighting/',
    },
} as const;

export type VintageWall = keyof typeof vintageWalls;
