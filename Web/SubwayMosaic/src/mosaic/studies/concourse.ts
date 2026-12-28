import { laterTilework, study } from '../study.ts';
import { exit, ind } from './ind.ts';

const name = { tablet: 'indConcourse' } as const;
const caption = { tablet: 'indCaption' } as const;

const whiteFrame = {
    tablet: 'indSoldier', wear: .18,
    colors: { outer: '#e8e5df', field: '#0d1013', letter: '#ebeee9' },
} as const;
const east167 = ind('grandConcourse', '167TH ST.', whiteFrame);
const east170 = ind('grandConcourse', '170TH ST.', whiteFrame);

const fordham = ind('fordham', 'FORDHAM RD.', {
    tablet: 'indMixed', colors: { field: '#191621', outer: '#3c3051', accent: '#69523d', letter: '#f2ede5' },
});

export const concourseLine = [
    study('D12', '155 St · Eighth Av', ['3e', 'IND_Concourse_155th_Street_Mosaic.jpg'],
        ind('eighth155', '155TH ST.-8TH AVE.', name),
        'The Manhattan end of the line names Eighth Avenue on the same slab. Both numbers carry an underlined TH.'),
    study('D12', '155 St · Tile caption', ['f3', 'From_the_D_train_td_08_-_155th_Street.jpg'],
        ind('eighth155', '155', caption),
        'Look beside the large tablet. The three black squares sit under the amber stripe, set into staggered white brick.'),
    study('D11', '161 St · River Av', ['f3', '161st_St_Yankee_Stadium_td_(2019-01-24)_15_-_IND.jpg'],
        ind('river', '161ST ST.-RIVER AVE.', name),
        'At Yankee Stadium, the mosaic gives the cross street, River Avenue. A short rule sits under the first ST.'),
    study('D10', '167 St · McClellan St', ['0b', 'Reopening_of_167_St_on_the_B,_D_lines_(46701858951).jpg'],
        { ...east167, ...exit('MCCLELLAN ST', 'right') },
        'The first c is small on its own black tile. A full blank tile separates McClellan from ST before the right arrow.', laterTilework),
    study('D10', '167 St · 167 St exit', ['0d', 'Reopening_of_167_St_on_the_B,_D_lines_(46701858381).jpg'],
        { ...east167, ...exit('167TH ST', 'left') },
        'The 167th Street exit points left. Thin white blocks turn upright along the top and bottom of the mosaic.', laterTilework),
    study('D09', '170 St', ['3f', 'IND_170th_Street_Mosaic.jpg'],
        { ...east170, ...exit('170TH ST', 'right') },
        'White tiles frame a field of black glass. A single course of staggered brick separates it from the right arrow.', laterTilework),
    study('D09', '170 St · Name tablet', ['73', '170th_Street_Station_09.jpg'],
        east170,
        'Another panel has no arrow beneath it. The amber stripe runs above the two short white courses.', laterTilework),
    study('D08', '174–175 Sts · 174 St exit', ['a2', '174th_175th_Street_Station_Mosaic_Tile.jpg'],
        ind('concourse174', '174TH-175TH ST.', { ...name, ...exit('174TH ST', 'right') }),
        'The white wall returns to a square grid. An amber frame encloses both numbers, with 174 alone on the right-pointing strip.'),
    study('D08', '174–175 Sts · 175 St exit', ['98', '174th–175th_Streets_IND_Concourse_175th_Mosaics.jpg'],
        ind('concourse174', '174TH-175TH ST.', { ...name, ...exit('175TH ST', 'left') }),
        'One street north, both numbers remain in the tablet. The separate arrow now points left to 175th Street.'),
    study('D07', 'Tremont Av', {
        source: 'https://www.nycsubway.org/perl/show?870',
        photoUrl: 'https://images.cf.nycsubway.org/images/i1/img_870.jpg',
    }, ind('tremont', 'TREMONT', caption),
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
    study('D04', 'Kingsbridge Rd', ['05', 'IND_Kingsbridge_Rd_14.JPG'],
        ind('kingsbridge', 'KINGSBRIDGE', caption),
        'Eleven black tiles spell out Kingsbridge under the blue band. The narrow I takes up the same square as the wide K.'),
    study('D03', 'Bedford Park Blvd', ['b9', 'Bedford_Pk_Blvd_IND_td_(2019-03-29)_13.jpg'],
        ind('bedfordPark', 'BEDFORD', caption),
        'The long green band crosses the station. Only the first word of the name appears in the black squares below.'),
    study('D01', 'Norwood · 205 St', ['0c', 'IND_Norwood-205th_Street_Tile_Caption.jpg'],
        ind('norwood', '205', caption),
        'The last stop uses three white numerals. Blue-green half tiles frame two full courses of olive.'),
];
