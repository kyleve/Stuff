import type { Design } from '../design.ts';
import { study, subwayPhoto } from '../study.ts';
import { exit, ind } from './ind.ts';
import type { IndWall } from '../walls/ind-catalog.ts';

function caption(wall: IndWall, text: string, settings?: Partial<Design>) {
    return ind(wall, text, {
        tablet: 'indCrosstownCaption', wear: .21, gloss: .55, grout: '#8b847a',
        colors: { field: '#101014', letter: '#eee9da' }, ...settings,
    });
}

const greenpoint = ind('greenpointExit', 'GREENPOINT AVE.', {
    tablet: 'indGreenpoint', wear: .21, gloss: .62, grout: '#958574',
    colors: { field: '#10141c', outer: '#1c5d44', letter: '#f9eee8' },
});

const nassauName = ind('nassauPlatform', 'NASSAU AVE.', {
    tablet: 'indGreenpoint', wear: .28, gloss: .65, grout: '#94856d',
    colors: { field: '#292622', outer: '#2f4c35', letter: '#ddd4c9' },
});

const metropolitan = ind('metropolitanEarly', 'METROPOLITAN AVE.', {
    tablet: 'indMetropolitan', line2: 'GRAND STREET', layout: 'subtitle', wear: .15, gloss: .53, grout: '#959394',
    colors: { field: '#13111b', outer: '#89ac9f', letter: '#f7f6f4' },
});

const flushing = ind('flushingName', 'FLUSHING AVE.', {
    tablet: 'indCrosstown', wear: .22, gloss: .56, grout: '#9b9783',
    colors: { field: '#647865', letter: '#ded9cd', outer: '#899f80' },
});

const myrtle = ind('willoughby', 'MYRTLE-', {
    tablet: 'indCrosstown', line2: 'WILLOUGHBY AV.', layout: 'equal', wear: .2, gloss: .61, grout: '#c3b79e',
    colors: { field: '#296658', letter: '#e5dbd6', outer: '#8fa691' },
});

const classon = ind('classonName', 'CLASSON AVE.', {
    tablet: 'indCrosstown', wear: .22, gloss: .58, grout: '#858270',
    colors: { field: '#566e57', letter: '#d0c9bd', outer: '#859475' },
});

const clinton = ind('clintonName', 'CLINTON-', {
    tablet: 'indCrosstown', line2: 'WASHINGTON AV.', layout: 'equal', wear: .26, gloss: .62, grout: '#817b62',
    colors: { field: '#526962', letter: '#b3b4b7', outer: '#809283' },
});

const fulton = ind('fultonPortland', 'FULTON ST.', {
    tablet: 'indCrosstown', wear: .24, gloss: .49, grout: '#b29a81',
    colors: { field: '#58766b', letter: '#e0d0c8', outer: '#7b9877' },
});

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
    study('G26', 'Greenpoint Av · Short caption', subwayPhoto(914), caption('greenpointCaption', 'GREENPT', {
        colors: { field: '#1d121c', letter: '#fff5f7' }, grout: '#b9a9a6', wear: .23,
    }), 'One white letter occupies each of seven black squares. At Greenpoint the two letters PT stand in for POINT.'),
    study('G26', 'Greenpoint Av · North end', ['00', 'IND_Crosstown_Greenpoint_Avenue_Mosaic.jpg'], {
        ...greenpoint, background: 'greenpointPlatform', ...exit('INDIA ST', 'left'),
        colors: { field: '#101a27', outer: '#1a794e', letter: '#f0e3dc' },
    }, 'One white course separates the name from INDIA ST. The arrowhead fills most of two black squares on the left.'),
    study('G26', 'Greenpoint Av · Left exit', subwayPhoto(100317), {
        ...greenpoint, ...exit('GREENPOINT AVE', 'left'),
    }, 'The period after AVE belongs to the glass name. The smaller letters below it stop at the arrow tail.'),
    study('G26', 'Greenpoint Av · Right exit', ['85', 'Greenpoint_Avenue_-_Queens_Bound_Platform.jpg'], {
        ...greenpoint, ...exit('GREENPOINT AVE', 'right'),
    }, 'On the Queens-bound platform the exit strip repeats the full name and points right.'),
    study('G26', 'Greenpoint Av · Wood bench', subwayPhoto(97213), {
        ...greenpoint, background: 'greenpointBench', wear: .35, grout: '#90836c',
        colors: { field: '#10100a', outer: '#1d461e', letter: '#c1b794' },
    }, 'Above the long wooden bench, the left GREENPT sits one square higher than the right. The band drops just before the tablet.'),
    study('G26', 'Greenpoint Av · Twin captions', subwayPhoto(122265), {
        ...greenpoint, background: 'greenpointPair', grout: '#7f7668',
        colors: { field: '#30393e', outer: '#386454', letter: '#bcbab2' },
    }, 'On this section of wall the green rows stay level. A pair of seven-square abbreviations sits just under the black border.'),
    study('G26', 'Greenpoint Av · Brooklyn', ['77', 'Greenpoint_Av_mezzanine_vc.jpg'], {
        ...nassau, tablet: 'indTransferRight', background: 'greenpointLanding', wear: .21, gloss: .5,
        colors: { field: '#2d4214', letter: '#fff0e1' }, grout: '#c4ab85',
    }, 'Below the fluorescent lights a green panel points right toward the Brooklyn platform. Compare the left arrow at Nassau Avenue.'),
    study('G28', 'Nassau Av · Short caption', subwayPhoto(925), caption('nassauCaption', 'NASSAU', {
        colors: { field: '#241b28', letter: '#fff7f4' }, grout: '#b7aaa6',
    }), 'The six black squares touch the foot of the stripe. Three courses of white tile run between the letters and the poster boards.'),
    study('G28', 'Nassau Av · Name tablet', ['c0', 'Nassau_Avenue_Station_Mosaic_Tile.jpg'], nassauName,
        'The two S curves turn through the dark field side by side. A pair of green rows runs above the name.'),
    study('G28', 'Nassau Av · Stepped band', subwayPhoto(161613), {
        ...nassauName, background: 'nassauStep', ...exit('NASSAU AVE', 'right'),
        colors: { field: '#0b090d', outer: '#213d24', letter: '#cfc4b5' }, gloss: .52, grout: '#75685d',
    }, 'At the left of the tablet, the lower black edge drops first. A third green square fills the gap until the upper edge follows.'),
    study('G28', 'Nassau Av · Brooklyn', ['5d', 'Brooklyn_Directional_Tile.JPG'], nassau,
        'The long arrow points left beneath BROOKLYN. Its tail has a notch cut into two rows of white glass.'),
    study('G28', 'Nassau Av · Long Island City', ['e3', 'Long_Island_City_&_Jamaica_Directional_Tile.JPG'], {
        ...nassau, tablet: 'indTransferRight', text: 'L.I. CITY AND JAMAICA',
    }, 'The longer of the two green arrows points right. Notice the small AND between the two Queens destinations.'),
    study('G29', 'Metropolitan Av · Grand Street', subwayPhoto(919), metropolitan,
        'In this 1999 view a second line names Grand Street. The mint frame steps away from the stripe as its black borders rise on the right.'),
    study('G29', 'Metropolitan Av · Left transfer', ['84', 'IND_Crosstown_Metropolitan_Avenue_Northbound_Platform.jpg'], {
        ...metropolitan, background: 'metropolitanNorth', ...exit('TO STREET & TRANSFER', 'left'),
        colors: { field: '#21150e', outer: '#7daa96', letter: '#fff7f2' }, grout: '#736150',
    }, 'The arrow on the northbound platform points left. Each end of the arrow spans three black squares.'),
    study('G29', 'Metropolitan Av · Right transfer', subwayPhoto(85986), {
        ...metropolitan, background: 'metropolitanTubes', ...exit('TO STREET & TRANSFER', 'right'),
        colors: { field: '#28271e', outer: '#709e72', letter: '#d9d9c4' }, grout: '#8a826b',
    }, 'Across the tracks, TO STREET & TRANSFER points right. The stripe drops one course under the left light.'),
    study('G30', 'Broadway · Name tablet', subwayPhoto(888), ind('broadwayEarly', 'BROADWAY', {
        tablet: 'indBroadway', colors: { field: '#0d0912', outer: '#829f8c', letter: '#f5eff8' },
        grout: '#766879', wear: .17,
    }), 'The dark field leaves several columns of glass at each end. In this 1999 photograph the stripe steps up to the left of the name.'),
    study('G30', 'Broadway · Platform exit', ['38', 'IND_Crosstown_Broadway_Mosaic.jpg'], ind('broadwayPipe', 'BROADWAY', {
        tablet: 'indBroadway', ...exit('BROADWAY', 'right'), wear: .24, gloss: .62,
        colors: { field: '#060a14', outer: '#78a681', letter: '#f4f4f3' }, grout: '#857b75',
    }), 'The pipe crosses the top green row. Below the glass letters, a short tiled strip points right to Broadway.'),
    study('G30', 'Broadway · Transposed letters', ['46', 'Broadway_Brodaway_IND_Crosstown.jpg'], caption('broadwayFrames', 'BRODAWAY', {
        colors: { field: '#171610', letter: '#eeeadd' }, grout: '#7b715c', wear: .31,
    }), 'A January 2010 photograph of the northbound platform shows BROADWAY and BRODAWAY side by side. In the second caption the D comes before the A.'),
    study('G31', 'Flushing Av · Short caption', subwayPhoto(24269), caption('flushingBoards', 'FLUSHING', {
        colors: { field: '#201d13', letter: '#fff9ea' }, grout: '#afa588',
    }), 'In this 2003 photograph the eight-letter captions line up over three empty poster boards. The middle board has room for two posters.'),
    study('G31', 'Flushing Av · Name tablet', ['9b', 'Flushing_Avenue_Station_Mosaic_Tile.jpg'], flushing,
        'Two rows of mounting holes remain below the name. Dark green edges frame the sage stripe above it.'),
    study('G31', 'Flushing Av · Stepped band', subwayPhoto(904), {
        ...flushing, background: 'flushingStep', ...exit('FLUSHING AVE', 'right'), grout: '#807567',
        colors: { field: '#273334', letter: '#fcf7f2', outer: '#778d73' },
    }, 'A 1999 view looking down the platform shows the step just past the period. FLUSHING AVE appears again on the right arrow.'),
    study('G31', 'Flushing Av · Wood bench', ['1b', 'Flushing_Avenue_-_Queens_Bound_Platform.jpg'], {
        ...flushing, background: 'flushingBench', ...exit('FLUSHING AVE', 'right'), grout: '#928d77', gloss: .68, wear: .49,
        colors: { field: '#91a598', letter: '#d8dbce', outer: '#93a48d' },
    }, 'On the Queens-bound platform a reflection crosses the foot of the letters. The wooden bench sits to the left of the exit strip.'),
    study('G32', 'Myrtle–Willoughby · Left exit', ['66', 'IND_Crosstown_Myrtle-Willoughby_Avenues_Mosaic.jpg'], {
        ...myrtle, ...exit('WILLOUGHBY AVE', 'left'),
    }, 'A single white square separates each end of the stripe from the frame. The raised hyphen hangs to the right of the centered MYRTLE.'),
    study('G32', 'Myrtle–Willoughby · Southbound', ['11', 'IND_Crosstown_Myrtle-Willougby_Avenues_Southbound_Platform.jpg'], {
        ...myrtle, background: 'myrtleExit', ...exit('MYRTLE AVE', 'right'), wear: .26, grout: '#897960',
        colors: { field: '#5c725a', letter: '#d1bcae', outer: '#839467' },
    }, 'Above the railings, an arrow points right to Myrtle Avenue. A step brings the stripe down to the top of the frame.'),
    study('G32', 'Myrtle–Willoughby · Queens-bound', ['1f', 'Myrtle–Willoughby_Avenues_-_Queens_Bound_Platform.jpg'], {
        ...myrtle, background: 'willoughbyNorth', ...exit('WILLOUGHBY AVE', 'right'), gloss: .67, grout: '#a7987b',
        colors: { field: '#709880', letter: '#fff9f2', outer: '#92b38e' },
    }, 'Light catches the glass between the two street names. On this side the exit strip points right to Willoughby Avenue.'),
    study('G32', 'Myrtle–Willoughby · Channel shadow', ['a0', 'Myrtle_Willoughby_Avenue_Mosaic_Tile.jpg'], {
        ...myrtle, background: 'willoughbyShadow', ...exit('WILLOUGHBY AVE', 'right'), gloss: .64, grout: '#a59f88',
        colors: { field: '#3d6755', letter: '#c8c0ba', outer: '#809775' },
    }, 'The suspended metal channel casts a shadow across MYRTLE. Reflected light picks out individual glass squares above the W.'),
    study('G33', 'Bedford–Nostrand · Bedford', ['08', 'Bedford_Nostrand_Avenue_Station.jpg'], caption('bedfordRecess', 'BEDFORD', {
        colors: { field: '#333035', letter: '#cbc4be' }, grout: '#463b36', wear: .34,
    }), 'The street names alternate under the stripe. A square metal cover and tiled recess sit directly below the F in BEDFORD.'),
    study('G33', 'Bedford–Nostrand · Nostrand', subwayPhoto(881), caption('nostrandRecess', 'NOSTRAND', {
        colors: { field: '#17131b', letter: '#fff8f4' }, grout: '#908699', wear: .16,
    }), 'In a 1999 view, one opening falls between BEDFORD and NOSTRAND. The next has a dark cover above it.'),
    study('G34', 'Classon Av · Name tablet', ['81', 'Classon_Avenue_Station_Mosaic_Tile.jpg'], classon,
        'A white course separates the tablet from the green tile band. The two S curves sit closer together than the C and L.'),
    study('G34', 'Classon Av · 1999', subwayPhoto(897), {
        ...classon, background: 'classonEarly', wear: .14, grout: '#cac0c5',
        colors: { field: '#35544d', letter: '#f1ecec', outer: '#93a68f' },
    }, 'On the right the flash picks out the pale green frame and individual pieces of AVE. The tablet has no exit strip.'),
    study('G34', 'Classon Av · Wood bench', subwayPhoto(100314), {
        ...classon, background: 'classonBench', wear: .32, gloss: .48, grout: '#5c4f48',
        colors: { field: '#63796c', letter: '#c3b5ae', outer: '#87956d' },
    }, 'The warm light in a 2009 view catches the upper edges of the letters above a wooden bench.'),
    study('G34', 'Classon Av · Short caption', ['49', 'Classon_Av_IND_SB_plat_jeh.jpg'], caption('classonBoards', 'CLASSON', {
        colors: { field: '#655336', letter: '#fff8e9' }, wear: .24, gloss: .65, grout: '#c6b496',
    }), 'The white reflection crosses CLASSON over the double poster board. The next caption sits above a single board.'),
    study('G34', 'Classon Av · Queens-bound', ['19', 'Classon_Avenue_-_Queens_Bound_Platform.jpg'], {
        ...classon, ...exit('CLASSON AVE', 'left'), background: 'classonExit', gloss: .65, wear: .13,
        colors: { field: '#7b9385', letter: '#cdd6cf', outer: '#97b29e' }, grout: '#cdcfc1',
    }, 'Above the last nine squares of the frame, a darker border meets the older green stripe. The arrow points left.'),
    study('G34', 'Classon Av · By the stairs', ['63', 'From_the_F_Train_td_(2019-10-23)_06_-_Classon_Avenue.jpg'], {
        ...classon, background: 'classonStairs', grout: '#9e8e7f', wear: .24,
        colors: { field: '#667f6a', letter: '#e1d9c9', outer: '#9ea481' },
    }, 'The dark border turns down three wall tiles past the end of the tablet. There is no arrow below the name.'),
    study('G35', 'Clinton–Washington · Name tablet', ['4a', 'Clinton–Washington_Avenues_IND_Crosstown_1297.JPG'], clinton,
        'The stripe rises just beyond the frame. Across the top of the tablet a white reflection breaks at the tile joints.'),
    study('G35', 'Clinton–Washington · Glass detail', subwayPhoto(149913), {
        ...clinton, background: 'clintonGlass', wear: .16, gloss: .54, grout: '#bcbe9b',
        colors: { field: '#416451', letter: '#e6dee0', outer: '#a49a89' },
    }, 'The A and V on the second line use three sloping rows of glass apiece. A square of four pieces makes the period.'),
    study('G35', 'Clinton–Washington · Bench bay', ['d1', 'Clinton_Washington_Crosstown_2_vc.jpg'], {
        ...clinton, background: 'clintonBench', wear: .42, gloss: .53, grout: '#b19b89',
        colors: { field: '#557659', letter: '#f3e5cf', outer: '#96aa84' },
    }, 'Ten fixing holes and a faint outline remain above the bench. The curb and the green band drop together on the right.'),
    study('G35', 'Clinton–Washington · Clinton Av', ['1c', 'Clinton_Washington_Crosstown_3_vc.jpg'], {
        ...clinton, ...exit('CLINTON AVE', 'right'), background: 'clintonExit', grout: '#a39575',
        colors: { field: '#87a487', letter: '#f1e7d4', outer: '#a0aa7d' },
    }, 'Below the two lines of green glass, a right arrow marks the exit at Clinton Avenue.'),
    study('G35', 'Clinton–Washington · By the stairs', subwayPhoto(149911), {
        ...clinton, background: 'clintonStairs', wear: .17, gloss: .58, grout: '#90725a',
        colors: { field: '#657256', letter: '#e6d6b2', outer: '#918953' },
    }, 'At the foot of the stairs the green band turns down and ends four tiles beyond the name. This tablet has no exit arrow.'),
    study('G35', 'Clinton–Washington · Schools in 1999', subwayPhoto(899), {
        ...clinton, background: 'clintonDirectory', wear: .22, gloss: .45, grout: '#c8bab4',
        colors: { field: '#57736e', letter: '#dfd0cd', outer: '#9da699' },
    }, 'Red arrows point to two schools at each exit. The directory belongs to the wall and keeps its wording when you edit the tablet.'),
    study('G35', 'Clinton–Washington · Clinton caption', ['09', 'From_the_F_Train_td_(2019-10-23)_04_-_Clinton–Washington_Avenues.jpg'], caption('clintonCaption', 'CLINTON', {
        colors: { field: '#221d2c', letter: '#dccdc9' }, grout: '#706160', gloss: .59,
    }), 'One black square carries each letter. The reflection in the white row above the C is broken into two bright streaks.'),
    study('G35', 'Clinton–Washington · Washington caption', ['a3', 'From_the_F_Train_td_(2019-10-23)_05_-_Clinton–Washington_Avenues.jpg'], caption('washingtonCaption', 'WASHINGTON', {
        colors: { field: '#140e13', letter: '#bbac98' }, grout: '#716050',
    }), 'WASHINGTON sits above a wide poster board. Look for CLINTON above the smaller board to the left.'),
    study('G36', 'Fulton St · South Portland Av', ['d6', 'IND_Crosstown_Fulton_Street_Mosaic_Name_Tablet.jpg'], {
        ...fulton, ...exit('SO PORTLAND AVE', 'left'),
    }, 'Two white squares interrupt the upper green course. A darker patch five tiles long begins a square earlier in the lower border.'),
    study('G36', 'Fulton St · Low exit', ['3d', 'Fulton_Street_Southbound_IND_Crosstown_Line_Platform,_December_2025.jpg'], {
        ...fulton, ...exit('FULTON ST', 'left'), background: 'fultonBlue', tablet: 'indCrosstownLow', grout: '#b6b6a6',
        colors: { field: '#778a80', letter: '#e5dbcf', outer: '#8b9d8b' },
    }, 'Blue light reflects in the top row of the frame. Two white rows separate the name from the FULTON ST arrow.'),
    study('G36', 'Fulton St · Name tablet', ['14', 'From_the_F_Train_td_(2019-10-23)_03_-_Fulton_Street.jpg'], {
        ...fulton, background: 'fultonPlain', grout: '#918167',
        colors: { field: '#5d725f', letter: '#c5bcae', outer: '#838a6d' },
    }, 'The tilework beneath this tablet is plain. Across the top a narrow reflection breaks over the green border.'),
    study('G36', 'Fulton St · Short captions', subwayPhoto(911), caption('fultonCovers', 'FULTON', {
        wear: .16, gloss: .62, colors: { field: '#140e19', letter: '#fffbf6' }, grout: '#807984',
    }), 'In 1999 the second FULTON sat one row lower than the first. The paired metal doors below them stay level.'),
    study('G36', 'Fulton St · Queens-bound', ['20', 'Fulton_Street_-_Crosstown_Queens_Bound_Platform.jpg'], {
        ...fulton, ...exit('SO PORTLAND AVE', 'left'), background: 'fultonBench', gloss: .57, wear: .28, grout: '#c6c0ac',
        colors: { field: '#839f96', outer: '#879a88', letter: '#dcd9d6' },
    }, 'The bench sits to the right of the arrow. In the next bay four small FULTON signs share three poster boards.'),
];
