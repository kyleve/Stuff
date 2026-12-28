import type { Design } from './design.ts';
import { study } from './study.ts';
import type { CanarsieWall } from './walls/canarsie-catalog.ts';

function glass(field: string, accent: string, outer: string, rim: string, trim: string) {
    return { field, accent, outer, rim, trim, letter: '#f5ebd5' };
}

// The accent is the contrasting glass scattered through the field. The
// same blue family runs from Graham to DeKalb with different edge glazes.
const glazes = {
    third: glass('#423852', '#825140', '#947050', '#987856', '#e0c085'),
    first: glass('#213982', '#514f67', '#99734b', '#718149', '#b27d31'),
    lorimer: glass('#70392a', '#365667', '#a1744b', '#667367', '#a28564'),
    graham: glass('#1e3872', '#4b4c64', '#b38c45', '#6f6b4e', '#c9a554'),
    grand: glass('#213464', '#8d492d', '#345455', '#825536', '#c79561'),
    montrose: glass('#394178', '#714647', '#a17446', '#717344', '#dea740'),
    morgan: glass('#935127', '#754133', '#8e7053', '#8f6239', '#ecd697'),
    jefferson: glass('#274564', '#84473b', '#263850', '#247060', '#dfa942'),
    dekalb: glass('#2a4066', '#655643', '#1b3150', '#d3b985', '#3f6459'),
    halsey: glass('#29457b', '#586676', '#344f42', '#bba149', '#638b79'),
    wilson: glass('#303e79', '#895539', '#1c6454', '#986335', '#dca037'),
    bushwick: glass('#493639', '#70513d', '#855c3d', '#453528', '#dfbe60'),
} satisfies Record<CanarsieWall, Design['colors']>;

function name(background: CanarsieWall, text: string, details?: Partial<Design>): Design {
    return { background, style: 'dual', tablet: 'canarsie', palette: 0, wear: .35, text, colors: glazes[background], ...details };
}

export const canarsie = [
    study('L05', '3 Av · L', ['aa', 'Third_Avenue_Mosaic_Tile_001.jpg'],
        name('third', 'THIRD AVE', { tablet: 'openWords' }),
        'The name spells out THIRD. A numeral 3 sits in the frieze above the white platform tiles.'),
    study('L06', '1 Av · L', ['b4', '1st_Avenue_BMT_IMG_9161.JPG'],
        name('first', 'FIRST AVE', { tablet: 'openWords' }),
        'Look for the open gap between FIRST and AVE, and the olive and brown blocks along the edges.'),
    study('L06', '1 Av · To street', ['54', '1st_Avenue_BMT_IMG_9164.JPG'],
        name('first', 'TO STREET', { tablet: 'arrowLeft' }),
        'A small exit tablet fits beside the doorway. The white arrow runs beneath both words.'),
    study('L10', 'Lorimer St', ['5c', 'Lorimer_Street_BMT_IMG_9156.JPG'],
        name('lorimer', 'LORIMER ST.'),
        'Blue pieces punctuate the brown field. This section of wall has no transfer strip below the name.'),
    study('L10', 'Lorimer St · Crosstown transfer', ['16', 'Lorimer_Street_BMT_Canarsie_Mosaic_to_IND_Crosstown.jpg'],
        name('lorimer', 'LORIMER ST.', { directions: [{ text: 'TO CROSSTOWN LINE', arrow: 'right' }] }),
        'The transfer to the G uses a separate row of black and white tiles below the older BMT mosaic.'),
    study('L11', 'Graham Av', ['09', 'Graham_Av_BMT_tile_jeh.JPG'],
        name('graham', 'GRAHAM AVE.'),
        'An ochre frame surrounds deep blue glass. The larger pieces in the band above pick up the same cool blue.'),
    study('L12', 'Grand St · L', ['07', 'Grand_Street_Mosaic_Tile_001.jpg'],
        name('grand', 'GRAND ST.'),
        'Rust and blue pieces alternate in the field. Green and brown blocks turn vertically at the ends.'),
    study('L13', 'Montrose Av', ['ee', 'Montrose_Avenue_Mosaic_Tile_005.jpg'],
        name('montrose', 'MONTROSE AVE.', { tablet: 'interlocked', wear: .45 }),
        'Cobalt, wine and nearly black glass sit beside one another. A single row of larger yellow and olive cubes frames the lettering.'),
    study('L14', 'Morgan Av', ['f5', 'Morgan_Avenue_BMT_002.JPG'],
        name('morgan', 'MORGAN AVE.'),
        'Look for the terracotta field and light, angular pieces above. The frieze repeats the initial M.'),
    study('L15', 'Jefferson St', ['72', 'Jefferson_Street_Mosaic_Tile_004.jpg'],
        name('jefferson', 'JEFFERSON ST.'),
        'Blue and green glazed blocks frame the smaller blue, brown and gray pieces. A gold line separates the two sizes.'),
    study('L16', 'DeKalb Av', ['17', 'DeKalb_Avenue_Mosaic_Tile.jpg'],
        name('dekalb', 'DEKALB AVE.'),
        'The name tablet has a broad blue border. Nearby, two smaller mosaics point toward different exits.'),
    study('L16', 'DeKalb Av · Stanhope St exit', ['75', 'DeKalb_Avenue_L_Stanhope_Street_Mosaic.JPG'],
        name('dekalb', 'TO STANHOPE ST.', { tablet: 'arrowLeft' }),
        'The arrow below STANHOPE points left. Compare the direction of the arrow on the DeKalb Avenue exit tablet.'),
    study('L16', 'DeKalb Av · DeKalb Av exit', ['15', 'DeKalb_Avenue_L_DeKalb_Mosaic.JPG'],
        name('dekalb', 'TO DEKALB AVE.', { tablet: 'arrowRight' }),
        'The D in the frieze sits above an arrow pointing right. Narrow tiles form the shaft and the feathered end.'),
    study('L19', 'Halsey St · L', ['90', 'Halsey_BMT_tile_jeh.JPG'],
        name('halsey', 'HALSEY ST.'),
        'A thin yellow seam sits inside the green border. Irregular blue, buff and cream pieces fill the band above.'),
    study('L19', 'Halsey St · George St exit', ['45', 'Halsey_St_vc.jpg'],
        name('halsey', 'TO GEORGE ST.', { tablet: 'arrowLeft' }),
        'The exit mosaic sits between two poster frames under an H medallion. Its arrow points left.'),
    study('L20', 'Wilson Av', ['c7', 'Wilson_Av_vc.jpg'],
        name('wilson', 'WILSON AVE.', { tablet: 'interlocked' }),
        'Green, blue and orange glazes repeat in the name tablet and in the frieze on the lower level.'),
    study('L21', 'Bushwick Av – Aberdeen St', ['f4', 'Bushwick_Avenue_Aberdeen_Street_Station_Mosaic_Tile.jpg'],
        name('bushwick', 'BUSHWICK AVE.', { line2: 'ABERDEEN ST.', layout: 'equal', wear: .5 }),
        'Two lines of serif capitals fill the wall tablet. The pillars across the platform use a much narrower alphabet.'),
    study('L21', 'Bushwick Av · Pillar', ['87', 'Bushwick-Aberdeen_Mosaic_Pillar-3.JPG'],
        name('bushwick', 'BUSHWICK', { line2: 'ABERDEEN', layout: 'equal', tablet: 'mosaicPier', background: 'bushwickPier',
            colors: glass('#4b342f', '#833d2c', '#ac7d47', '#69503f', '#d1b36a') }),
        'The pillar omits both street suffixes. Narrow strips of white tile form the letters among larger squares of glass.'),
    study('L21', 'Bushwick Av · Exit', ['4b', 'To_Bushwick_Avenue_Directional_Mosaic_Tile.jpg'],
        name('bushwick', 'TO BUSHWICK AVE.', { tablet: 'arrowLeft' }),
        'The left-pointing arrow is built into the brown glass field. Its white shaft runs just below the baseline.'),
];
