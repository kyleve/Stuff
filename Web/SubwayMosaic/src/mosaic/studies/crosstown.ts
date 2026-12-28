import type { Design } from '../design.ts';
import { study, subwayPhoto } from '../study.ts';
import { ind } from './ind.ts';
import type { IndWall } from '../walls/ind-catalog.ts';

function caption(wall: IndWall, text: string, settings?: Partial<Design>) {
    return ind(wall, text, {
        tablet: 'indCrosstownCaption', wear: .21, gloss: .55, grout: '#8b847a',
        colors: { field: '#101014', letter: '#eee9da' }, ...settings,
    });
}

const nassau: Design = {
    style: 'ind', tablet: 'indTransferLeft', background: 'nassauLanding', palette: 2, wear: .27, gloss: .51,
    text: 'BROOKLYN', colors: { field: '#193919', letter: '#e6ddca' }, grout: '#887963',
};

const avenue: Design = {
    style: 'ind', tablet: 'indStreetRight', background: 'courtAvenue', palette: 2, wear: .26, gloss: .43,
    text: '45TH AVE.', colors: { field: '#283e22', letter: '#d8ceb4' }, grout: '#a49980',
};

const ramp: Design = {
    ...avenue, tablet: 'indStreetLeft', background: 'courtRamp', text: '45TH ROAD', wear: .17, gloss: .65,
    colors: { field: '#1c3918', letter: '#e1dbcd' }, grout: '#969587',
};

export const crosstown = [
    study('G22', 'Court Sq · Track wall', ['83', 'Court_Square_NYC_Subway_IND_Crosstown_Line_Tiles.jpg'], caption('courtTrack', 'COURT SQ', {
        colors: { field: '#1f1c17', letter: '#d9d4c7' }, grout: '#665a46',
    }), 'The square between COURT and SQ carries no letter. The Q ends in a short white tail just below the curve.'),
    study('G22', 'Court Sq · 45 Avenue', ['8f', 'Court_Sq_Subway_td_(2019-04-11)_29_-_IND_Crosstown_Mezzanine.jpg'], avenue,
        'A green panel points right to 45th Avenue. The raised TH leaves one clear row between the letters and the rule.'),
    study('G22', 'Court Sq · 45 Road left', ['2a', 'Court_Sq_Subway_td_(2019-04-16)_16_-_IND_Crosstown_Mezzanine.jpg'], {
        ...avenue, tablet: 'indStreetLeft', background: 'courtRoad', text: '45TH ROAD',
    }, 'Under the pipes, the arrow points left to 45th Road. A narrow black frame joins the tile stripe on either side.'),
    study('G22', 'Court Sq · 45 Road right', ['d6', 'Court_Sq_Subway_td_(2019-04-16)_20_-_IND_Crosstown_Mezzanine.jpg'], {
        ...ramp, tablet: 'indStreetRight', background: 'courtRoadRight',
    }, 'On the ramp the same words appear above a right arrow. The overhead light reflects in the upper rows of glass.'),
    study('G22', 'Court Sq · Ramp to the 7', ['d0', 'Court_Sq_Subway_td_(2019-04-16)_22_-_IND_Crosstown_Mezzanine.jpg'], ramp,
        'The 45th Road arrow points left on this side of the ramp. The black stripe rises three squares on the left and one on the right.'),
    study('G22', 'Court Sq · Across the ramp', ['31', 'Court_Sq_Subway_td_(2019-04-16)_23_-_IND_Crosstown_Mezzanine,_IRT_Transfer.jpg'], {
        ...ramp, tablet: 'indStreetRight', background: 'courtRampAcross',
    }, 'At the left edge of the view from the escalator, the 45th Road arrow points right. On this wall each turn is two squares high.'),
    study('G24', '21 St · Stepped band', ['d8', 'IND_Crosstown_21st_Street-Van_Alst_Tile_Caption.jpg'], caption('vanAlst', '21', {
        colors: { field: '#0d151f', letter: '#ede5e5' }, grout: '#6d594c', wear: .26,
    }), 'The black borders climb on opposite sides of the 21. Between them, three green squares fit where there were two.'),
    study('G24', '21 St · Track wall', subwayPhoto(933), caption('vanAlstTrack', '21', { wear: .28 }),
        'A view down the tracks in 1999 shows the same short caption repeating under a level stretch of tile.'),
    study('G24', '21 St · Street exit', ['41', 'IND_Crosstown_21st_Street-Van_Alst_Mosaic.jpg'], {
        ...nassau, tablet: 'indStreetLeft', text: '21ST ST.', background: 'vanAlstLanding',
        colors: { field: '#173a21', letter: '#eee5da' }, grout: '#9b927d',
    }, 'The small raised ST ends the number. The larger ST. beside it spells out the street abbreviation again.'),
    study('G26', 'Greenpoint Av · Brooklyn', ['77', 'Greenpoint_Av_mezzanine_vc.jpg'], {
        ...nassau, tablet: 'indTransferRight', background: 'greenpointLanding', wear: .21, gloss: .5,
        colors: { field: '#2d4214', letter: '#fff0e1' }, grout: '#c4ab85',
    }, 'Below the fluorescent lights a green panel points right toward the Brooklyn platform. Compare the left arrow at Nassau Avenue.'),
    study('G28', 'Nassau Av · Brooklyn', ['5d', 'Brooklyn_Directional_Tile.JPG'], nassau,
        'The long arrow points left beneath BROOKLYN. Its tail has a notch cut into two rows of white glass.'),
    study('G28', 'Nassau Av · Long Island City', ['e3', 'Long_Island_City_&_Jamaica_Directional_Tile.JPG'], {
        ...nassau, tablet: 'indTransferRight', text: 'L.I. CITY AND JAMAICA',
    }, 'The longer of the two green arrows points right. Notice the small AND between the two Queens destinations.'),
];
