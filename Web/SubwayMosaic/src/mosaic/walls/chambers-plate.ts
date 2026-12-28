import { rectangle, type Point, type Polygon } from '../../rendering/geometry.ts';
import { captionInk } from '../caption.ts';
import { curve } from '../ind/print-curves.ts';
import { disc, type WallContext } from './geometry.ts';

// Narrow enamel capitals. Each cell on the full CHMBRS plate
// measures just under half a cap height, including the spacing.
// https://www.nycsubway.org/perl/show?2056
// https://www.nycsubway.org/perl/show?5675
function letter(key: string): Polygon[] {
    const left = rectangle(.143, 0, .157, 1);
    const right = rectangle(.701, 0, .157, 1);
    const bowl = (y: number): Polygon => [
        [.265, y], ...curve([.534, y], [.807, y], [.875, y + .071], [.875, y + .259]),
        ...curve([.875, y + .259], [.875, y + .449], [.789, y + .527], [.532, y + .527]),
        [.265, y + .527], [.265, y + .464],
        ...curve([.532, y + .464], [.686, y + .464], [.714, y + .393], [.714, y + .259]),
        ...curve([.714, y + .259], [.714, y + .126], [.671, y + .063], [.532, y + .063]), [.265, y + .063],
    ];
    switch (key) {
        case 'C': return [[
            ...curve([.855, .193], [.858, -.078], [.144, -.062], [.144, .17]),
            ...curve([.144, .83], [.144, 1.062], [.858, 1.078], [.855, .785]),
            ...curve([.702, .785], [.706, .98], [.304, .975], [.304, .822]),
            ...curve([.304, .178], [.304, .026], [.706, .021], [.702, .193]),
        ]];
        case 'H': return [left, right, rectangle(.27, .469, .46, .065)];
        case 'M': return [left, right, [[.143, 0], [.3, 0], [.501, .523], [.701, 0], [.858, 0], [.555, .737], [.445, .737]]];
        case 'B': return [left, bowl(0), bowl(.473)];
        case 'R': return [left, bowl(0), [[.429, .49], [.601, .49], [.901, 1], [.725, 1]]];
        case 'S': return [[
            ...curve([.838, .179], [.844, -.072], [.148, -.061], [.148, .15]),
            ...curve([.148, .15], [.148, .365], [.697, .66], [.697, .835]),
            ...curve([.697, .835], [.697, .981], [.303, .964], [.303, .805]),
            ...curve([.147, .805], [.147, 1.077], [.854, 1.05], [.854, .835]),
            ...curve([.854, .835], [.854, .641], [.305, .338], [.305, .151]),
            ...curve([.305, .151], [.305, .043], [.679, .008], [.679, .179]),
        ]];
        default: return captionInk(key, { style: 'ind', tablet: 'indCrosstownCaption' });
    }
}

export function chambersPlate(
    { tile, fired }: WallContext, left: number, top: number, width: number, label: string,
) {
    const height = .516 * width;
    const cell = Math.min(.19, .91 / label.length);
    const x = .5 - cell * label.length / 2;
    const marks = Array.from(label).flatMap((key, index) => letter(key).map(path =>
        path.map(([u, v]): Point => [x + cell * (index + u), .19 + .606 * v])));
    tile(rectangle(left, top + height * .053, width, height), '#262735', 1.71, 'plaster');
    fired(rectangle(left, top, width, height), '#fefcf4', [{ marks, color: '#121020' }], 1.83);
    for (const u of [.321, .641]) tile(disc(left + u * width, top + .104 * height, .019 * height), '#362d35', 2, 'plaster');
    for (const u of [.052, .5, .948]) {
        for (const v of [.067, .931]) tile(disc(left + u * width, top + v * height, .028 * height), '#595658', 2, 'plaster');
    }
}
