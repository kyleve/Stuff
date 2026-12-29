import type { Design } from '../design.ts';
import { laterTilework, study, subwayPhoto } from '../study.ts';
import { exit, ind } from './ind.ts';

const name = { tablet: 'indConcourse' } as const;
const caption = { tablet: 'indCaption' } as const;

const east167 = ind('mcclellan', '167TH ST.', {
    tablet: 'indTightBrick', wear: .14, grout: '#75635b',
    colors: { outer: '#dad4d1', field: '#191715', letter: '#dfdad2' },
});
const east170 = ind('concourse170', '170TH ST.', {
    tablet: 'indBrick', wear: .18, grout: '#503f36',
    colors: { outer: '#e6e3e4', field: '#0d1010', letter: '#d4d9d6' },
});

const fordham = ind('fordham', 'FORDHAM RD.', {
    tablet: 'indMixed', colors: { field: '#191621', outer: '#3c3051', accent: '#69523d', letter: '#f2ede5' },
});

const stairs = {
    river: '#873919', stairs170: '#9c3615', stairs174: '#8e5427',
    fordham: '#341e25', kingsbridge: '#192041', bedfordPark: '#1b4c31',
};

function stair(
    station: keyof typeof stairs, text: string, arrow: 'left' | 'right' | 'both',
    background: Design['background'] = 'stairHall',
): Design {
    const tablet = arrow === 'left' ? 'indStairLeft' : arrow === 'right' ? 'indStairRight' : 'indStairBoth';
    return ind(station, text, {
        tablet, background, wear: .37,
        colors: { field: stairs[station], letter: '#f2ecdc' },
        ...(station === 'stairs170' ? { grout: '#a08d76', gloss: .59 } : {}),
    });
}

export const concourseLine = [
    study('D13', '145 St · Lower level', ['e8', '145th_Street_Southbound_IND_Concourse_Line_Platform,_December_2026.jpg'],
        ind('lower145', '145', caption),
        'On the B and D level, three black squares spell out 145. A full course of white tile separates them from the amber stripe.'),
    study('D12', '155 St · Eighth Av', ['3e', 'IND_Concourse_155th_Street_Mosaic.jpg'],
        ind('eighth155', '155TH ST.-8TH AVE.', name),
        'The 155 St panel names Eighth Avenue on the same slab. Both numbers carry an underlined TH.'),
    study('D12', '155 St · Tile caption', ['f3', 'From_the_D_train_td_08_-_155th_Street.jpg'],
        ind('eighth155', '155', caption),
        'Look beside the large tablet. The three black squares sit under the amber stripe, set into staggered white brick.'),
    study('D11', '161 St · River Av', ['f3', '161st_St_Yankee_Stadium_td_(2019-01-24)_15_-_IND.jpg'],
        ind('river', '161ST ST.-RIVER AVE.', name),
        'At Yankee Stadium, the mosaic gives the cross street, River Avenue. A short rule sits under the first ST.'),
    study('D11', '161 St · Uptown', ['89', '161st_St_Yankee_Stadium_td_(2019-01-24)_08_-_IND_Uptown.jpg'],
        stair('river', 'UPTOWN', 'right'),
        'In the passage, UPTOWN fits on two courses of wall tile. A row of small white squares forms the shaft under the word.'),
    study('D11', '161 St · Downtown', ['0a', '161st_St_Yankee_Stadium_td_(2019-01-24)_16_-_IND_Downtown.jpg'],
        stair('river', 'DOWNTOWN', 'right'),
        'Another wall points right to downtown trains. The two Ws are the widest letters.'),
    study('D11', '161 St · To street', ['71', '161st_St_Yankee_Stadium_td_(2019-01-24)_17_-_IND.jpg'],
        stair('river', 'TO STREET', 'right'),
        'The small TO occupies four rows of glass. The letters in STREET are six pieces high.'),
    study('D10', '167 St · McClellan St', ['0b', 'Reopening_of_167_St_on_the_B,_D_lines_(46701858951).jpg'],
        { ...east167, ...exit('MCCLELLAN ST', 'right') },
        'A small c fills its own black square. Above, the stripe drops three tiles after its lower edge turns beside the name.', laterTilework),
    study('D10', '167 St · 167 St exit', ['0d', 'Reopening_of_167_St_on_the_B,_D_lines_(46701858381).jpg'],
        {
            ...east167, ...exit('167TH ST', 'left'), background: 'concourseBench', grout: '#9b8980',
            colors: { outer: '#e3dbd6', field: '#221f1d', letter: '#e2dad2' },
        },
        'Above the six seats the arrow points left. Ten columns of dark glass come before the 1 in the name.', laterTilework),
    study('D10', '167 St · Stepped band', subwayPhoto(835), {
        ...east167, ...exit('167TH ST', 'left'), background: 'east167', wear: .3, grout: '#84767d',
        colors: { outer: '#e5e4f3', field: '#402c42', letter: '#ece6f1' },
    }, 'The step falls to the right of the name in this 1999 view. The two smaller numbers follow the change in height.', laterTilework),
    study('D10', '167 St · Tile caption', subwayPhoto(157792),
        ind('grandConcourse', '167', {
            tablet: 'indNumber', grout: '#897263', wear: .18,
            colors: { field: '#101010', letter: '#fff6ed' },
        }),
        'Between the long tablets, three black squares give just the number. Two courses of brick separate it from the black trim.', laterTilework),
    study('D09', '170 St', ['3f', 'IND_170th_Street_Mosaic.jpg'],
        { ...east170, ...exit('170TH ST', 'right') },
        'Thirty upright tiles fit between the square corners above 170. Below, a centered arrow fits into two courses of brick.', laterTilework),
    study('D09', '170 St · 171 St exit', subwayPhoto(841), {
        ...east170, ...exit('171ST ST', 'left'), background: 'concourse171', grout: '#83787b',
        colors: { outer: '#eae7ec', field: '#291f2d', letter: '#eee9ed' },
    }, 'In the 1999 photograph the camera flash lights the left end. The tablet says 170 but the arrow points to 171st Street.', laterTilework),
    study('D09', '170 St · Name tablet', ['73', '170th_Street_Station_09.jpg'],
        {
            ...east170, background: 'concourseName', grout: '#ac948a',
            colors: { outer: '#e2d0d0', field: '#282329', letter: '#d2c3c5' },
        },
        'Here the bricks continue below 170 without an arrow. Above the bright amber row, short upright tiles follow the vault.', laterTilework),
    study('D09', '170 St · Vault in 2008', subwayPhoto(90168), {
        ...east170, background: 'concourseVault', grout: '#785548', wear: .36,
        colors: { outer: '#e7d7cb', field: '#2a231b', letter: '#e0d3c7' },
    }, 'A small 170 sits beside a larger one. The reflected lights cross both ends of the glass and fade through the middle.', laterTilework),
    study('D09', '170 St · Double arrow', ['e7', '170th_Street_Station_02.jpg'],
        stair('stairs170', '170TH ST.', 'both', 'stairs170'),
        'Across four courses of white brick, the orange mosaic points both ways. The underline beneath TH is six pieces long.'),
    study('D08', '174–175 Sts · 174 St exit', ['a2', '174th_175th_Street_Station_Mosaic_Tile.jpg'],
        ind('concourse174', '174TH-175TH ST.', { ...name, ...exit('174TH ST', 'right') }),
        'The white wall returns to a square grid. An amber frame encloses both numbers, with 174 alone on the right-pointing strip.'),
    study('D08', '174–175 Sts · 175 St exit', ['98', '174th–175th_Streets_IND_Concourse_175th_Mosaics.jpg'],
        ind('concourse174', '174TH-175TH ST.', { ...name, ...exit('175TH ST', 'left') }),
        'One street north, both numbers remain in the tablet. The separate arrow now points left to 175th Street.'),
    study('D08', '174–175 Sts · Up Town trains', ['1b', '174th–175th_Streets_IND_Concourse;_Up_Town_Trains.jpg'],
        stair('stairs174', 'UP TOWN TRAINS', 'left'),
        'The lettering leaves a gap between UP and TOWN. Look below the U for the narrow point of the left arrow.'),
    study('D08', '174–175 Sts · Downtown trains', ['d0', '174th–175th_Streets_IND_Concourse;_Downtown_Trains.jpg'],
        stair('stairs174', 'DOWNTOWN TRAINS', 'right'),
        'DOWNTOWN runs together here. The broad tail starts below the first O and the point faces right.'),
    study('D08', '174–175 Sts · East side', ['34', '174th–175th_Streets_IND_Concourse;_East_Side_Mosaic.jpg'],
        stair('stairs174', 'EAST SIDE OF CONCOURSE', 'right', 'stairs174'),
        'The warm brown field meets the black edge of the amber stripe. The arrow points right to the east side of the street.'),
    study('D08', '174–175 Sts · West side', ['35', '174th–175th_Streets_IND_Concourse;_West_Side_Mosaic.jpg'],
        stair('stairs174', 'WEST SIDE OF CONCOURSE', 'left'),
        'In another part of the mezzanine, white tile surrounds the brown glass. The west side arrow points left.'),
    study('D07', 'Tremont Av', subwayPhoto(870), ind('tremont', 'TREMONT', caption),
        'Across the tracks, seven white letters repeat beneath three rows of maroon tile. Narrow black courses edge the stripe.'),
    study('D06', '182–183 Sts', ['71', 'IND_Concourse_182nd-183rd_Streets_Mosaic_Name_Tablet.jpg'],
        ind('claret', '182ND-183RD ST.', { ...name, ...exit('182ND ST', 'right') }),
        'ND and RD each have a rule beneath them. The arrow points to the 182nd Street end of the platform.'),
    study('D06', '182–183 Sts · Name tablet', ['a3', '182nd_183rd_Street_Station_Mosaic_Tile.jpg'],
        ind('claret', '182ND-183RD ST.', name),
        'White tiles continue below this example without a direction strip. Maroon tile surrounds the dark glass.'),
    study('D06', '182–183 Sts · 183 caption', ['f2', 'IND_Concourse_182nd-183rd_Streets_Tile_Captions.jpg'],
        ind('claret', '183', caption),
        'Small captions use one street number at a time. Change the last digit to 2 for the other label shown in the photograph.'),
    study('D05', 'Fordham Rd', ['fb', 'Fordham_Road_Station_Mosaic_Tile.jpg'],
        fordham,
        'Three rows of deep violet run above the name. The same violet frames the white lettering.'),
    study('D05', 'Fordham Rd · 188 St exit', ['55', 'IND_Concourse_Fordham_Road_Mosaic_and_Stair.jpg'],
        { ...fordham, ...exit('188TH ST', 'left') },
        'Near the stairs, the ten-tile strip points left to 188th Street. The two small letters above the rule share a single square.'),
    study('D05', 'Fordham Rd · Fordham Rd exit', ['c8', 'IND_Fordham_Road_16.JPG'],
        { ...fordham, ...exit('FORDHAM RD', 'left') },
        'Here the smaller strip repeats the street above it. Tan glass glints among the dark pieces around the letters.'),
    study('D05', 'Fordham Rd · Tile caption', ['79', 'IND_Fordham_Road_Tile_Caption.jpg'],
        ind('fordham', 'FORDHAM', caption),
        'The caption ends at the M. Above it, the violet field meets the black edging in half-height tiles.'),
    study('D05', 'Fordham Rd · Change booth', ['6c', 'IND_Fordham_Road_14.JPG'],
        stair('fordham', 'CHANGE BOOTH', 'right'),
        'Beyond the turnstile, a short arrow points right to the change booth. The round backs of the two Os sit side by side.'),
    study('D04', 'Kingsbridge Rd', ['05', 'IND_Kingsbridge_Rd_14.JPG'],
        ind('kingsbridge', 'KINGSBRIDGE', caption),
        'Eleven black tiles spell out Kingsbridge under the blue band. The narrow I takes up the same square as the wide K.'),
    study('D04', 'Kingsbridge Rd · East side', ['cd', 'IND_Kingsbridge_Rd_02.JPG'],
        stair('kingsbridge', 'EAST SIDE OF CONCOURSE', 'right'),
        'The same phrase appears at 174–175 Sts in brown. At Kingsbridge Road the field is dark blue.'),
    study('D04', 'Kingsbridge Rd · Downtown trains', ['15', 'IND_Kingsbridge_Rd_09.JPG'],
        stair('kingsbridge', 'DOWNTOWN TRAINS', 'left'),
        'The arrow points left toward the stairway. A pipe crosses the tops of several letters in the reference.'),
    study('D03', 'Bedford Park Blvd', ['b9', 'Bedford_Pk_Blvd_IND_td_(2019-03-29)_13.jpg'],
        ind('bedfordPark', 'BEDFORD', caption),
        'The long green band crosses the station. Only the first word of the name appears in the black squares below.'),
    study('D03', 'Bedford Park Blvd · West side', ['b3', 'Bedford_Pk_Blvd_IND_03.jpg'],
        stair('bedfordPark', 'WEST SIDE OF CONCOURSE', 'right'),
        'A long right arrow follows the handrail toward the stairs. The green glass turns around the white letters.'),
    study('D03', 'Bedford Park Blvd · East side', ['c3', 'Bedford_Pk_Blvd_IND_td_(2019-03-29)_05.jpg'],
        stair('bedfordPark', 'EAST SIDE OF CONCOURSE', 'right'),
        'On a different wall the east side arrow also points right. A bright red pipe runs over it in the photograph.'),
    study('D01', 'Norwood · 205 St', ['0c', 'IND_Norwood-205th_Street_Tile_Caption.jpg'],
        ind('norwood', '205', caption),
        'The last stop uses three white numerals. Blue-green half tiles frame two full courses of olive.'),
];
