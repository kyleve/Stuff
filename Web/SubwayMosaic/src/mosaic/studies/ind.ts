import type { Design, Direction } from '../design.ts';
import { indWalls, type IndWall } from '../walls/ind-catalog.ts';

export function ind(background: IndWall, text: string, details?: Partial<Design>): Design {
    const { fill, palette } = indWalls[background];
    return {
        background, text, palette, style: 'ind', tablet: 'indName', wear: .3,
        colors: { field: '#12141b', outer: fill, letter: '#f4f1e9' },
        ...details,
    };
}

export function exit(text: string, arrow: Direction['arrow']) {
    return { directions: [{ text, arrow }] };
}
