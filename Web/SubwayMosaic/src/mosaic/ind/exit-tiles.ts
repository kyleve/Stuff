import type { Design } from '../design.ts';

// A 46 St exit pointing left starts at the third joint over the
// bench, and one joint earlier in the 2003 photograph. The right
// arrow has both an intact version and one with the TH and S gone.
// https://commons.wikimedia.org/wiki/File:46th_St_IND_td_(2022-10-03)_07.jpg
// https://www.nycsubway.org/perl/show?27769
// https://commons.wikimedia.org/wiki/File:46th_Street_Station_Mosaic_Tile_003.jpg
const left = [
    { id: 'bench46', title: 'One tile left', shift: -1 },
    { id: 'early46', title: 'Two tiles left', shift: -2 },
] as const;
const right = [
    { id: 'patch46', title: 'Missing TH and S', shift: 0, patch: { first: 4, count: 2 } },
] as const;

// The left-pointing exit in the 2009 bay begins at the ninth joint,
// one over from the left arrow under the 1998 tablet.
// https://www.nycsubway.org/perl/show?107681
const steinway = [{ id: 'offset34', title: 'One tile right', shift: 1 }] as const;

// In the 2007 platform view and the 2018 close-up the last square of
// the arrow has been replaced by plain tile. The other nine stay put.
// https://www.nycsubway.org/perl/show?73011
// https://commons.wikimedia.org/wiki/File:NYC,_to_Vandam.jpg
const vandam = [{ id: 'vandam', title: 'Missing arrow tip', shift: 0, omitTip: true }] as const;

export type ExitTiles = (typeof left | typeof right | typeof steinway | typeof vandam)[number];
type Subject = Pick<Design, 'tablet' | 'directions'>;

export function exitChoices({ tablet, directions }: Subject): readonly ExitTiles[] {
    if (directions?.length !== 1) return [];
    const { arrow, text } = directions[0];
    if (tablet === 'indSpring' && text === 'VANDAM' && arrow === 'right') return vandam;
    if (tablet === 'indSteinway' && text === '34TH AV' && arrow === 'left') return steinway;
    if (tablet !== 'indQueens' || text !== '46TH ST') return [];
    return arrow === 'left' ? left : arrow === 'right' ? right : [];
}

export function exitTilesFor(design: Subject, key: string | null | undefined) {
    return key ? exitChoices(design).find(option => option.id === key) : undefined;
}
