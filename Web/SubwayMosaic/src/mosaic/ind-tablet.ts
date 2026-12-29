import { random, rectangle, type PlaceTile } from '../rendering/geometry.ts';
import { captionName } from './caption.ts';
import { indFrame, type CaptionArrangement, type GlassField, type IndTablet } from './ind/frames.ts';
import type { Design } from './design.ts';
import { indSquare, passagePitch, wallTile } from './walls/geometry.ts';
import { brickSurround } from './ind/brick.ts';
import { downtownTablet } from './ind/downtown.ts';
import { crosstownTablet } from './ind/crosstown-letters.ts';
import { transfer } from './ind/transfer.ts';
import { passage } from './ind/passage.ts';
import { concourse } from './ind-guide.ts';
import { ribbon, ribbonPitch } from './ribbon.ts';
import { stairway } from './ind-stairs.ts';
import { pairedLetters, pennTablet, streetAndAvenue } from './eighth-letters.ts';
import { newtownTablet } from './ind/newtown.ts';
import { museumTablet } from './museum-letters.ts';
import { inlaidBand } from './ind-band.ts';
import { marker } from './ind-marker.ts';
import { indPitch } from './ind.ts';
import { nameLine, placeLine } from './lines.ts';
import { surround } from './surround.ts';

const squares = { width: indSquare, height: indSquare };
const shortEdge = wallTile({ grid: 'longBrick', pitch: indSquare }).height;

// The IND also identifies stops with small, single-tile letters below
// the color band. Queens Plaza inserts a black square between letters.
function caption(design: Design, place: PlaceTile, arrangement?: CaptionArrangement) {
    const name = captionName(design, arrangement, indSquare, place);
    const inset = arrangement === 'framed' ? indSquare / 2 : 0;
    if (inset) surround(name.width, name.height, 0, inset, indSquare, 'caption', place);
    return { ...name, inset, captionGrid: squares, caption: inset ? undefined : name.caption };
}

export function indTablet(id: IndTablet, design: Design, place: PlaceTile) {
    // Directions are part of the editable foreground. Select their
    // grid with the tablet so switching walls never moves a painted cut.
    const frame = indFrame(id);
    switch (frame.form) {
        case 'band': return { ...inlaidBand(design, frame.row, indSquare, place), captionGrid: squares };
        case 'ribbon': return { ...ribbon(design, place), captionGrid: { width: ribbonPitch, height: ribbonPitch } };
        case 'marker': return {
            ...marker(design, indSquare, place),
            captionGrid: design.line2 ? squares : wallTile({ grid: 'upright', pitch: indSquare }),
        };
        case 'passage': return { ...passage(design, frame, indSquare, place), captionGrid: squares };
        case 'downtown': {
            const { draw, ...tablet } = downtownTablet(design, frame, indSquare);
            draw(place);
            return { ...tablet, captionGrid: squares };
        }
        case 'crosstown': return {
            ...crosstownTablet(design, frame, indSquare, place),
            captionGrid: frame.setting === 'south' ? {
                ...squares, placement: 'leftOnTie' as const, gap: frame.exit === 'low' ? 2 * indSquare : indSquare,
            } : squares,
        };
        case 'penn': return { ...pennTablet(design, frame.border, indSquare, place), captionGrid: squares };
        case 'newtown': return { ...newtownTablet(design, indSquare, place), captionGrid: squares };
        case 'museum': return { ...museumTablet(design, indSquare, place), captionGrid: squares };
        case 'transfer': {
            // Spring Street's arrows sit in the same platform wall
            // as the name tablet, with a six-square plaque above.
            const pitch = frame.setting === 'underpass' ? indSquare : passagePitch;
            return { ...transfer(design, frame, pitch, place), captionGrid: { width: pitch, height: pitch } };
        }
        case 'stair': return {
            ...stairway(design, frame.arrow, passagePitch, place),
            captionGrid: { width: passagePitch, height: passagePitch },
        };
        case 'squares': return caption(design, place, frame.arrangement);
        case 'guide': return { ...concourse(design, frame.arrow, place), captionGrid: wallTile({ grid: 'upright', pitch: passagePitch }) };
        case 'lower': case 'name': break;
        default: return frame satisfies never;
    }
    const paired = pairedLetters(frame, design.layout);
    if (paired && design.line2) {
        return {
            ...streetAndAvenue(paired.upper(design.text), paired.lower(design.line2), indSquare, place),
            captionGrid: { ...squares, placement: 'rightOfCenter' as const },
        };
    }
    const first = nameLine(design.text, design);
    const second = design.line2 ? nameLine(design.line2, design) : undefined;
    const subtitle = second && design.layout === 'subtitle';
    if (frame.form === 'lower') {
        // The upright tiles on the lower platform at 42 St fit ten
        // glass pieces to a course. The black stripe touches the name.
        // https://www.nycsubway.org/perl/show?95451
        const grid = wallTile({ grid: 'upright', pitch: indSquare });
        const lower = subtitle ? 10 : 15;
        const run = Math.max(first.width * 15, (second?.width ?? 0) * lower) / 16;
        const rows = second ? 50 : 30;
        const unit = grid.height / 10;
        const width = Math.round((run + 16) * unit / grid.width) * grid.width;
        const draw = glassGrid({ alignment: 'left' }, place, width, rows, unit);
        draw(first, 15, 14.5);
        if (second) draw(second, lower, 42 - lower / 2);
        return {
            width, height: rows * unit, inset: 0, captionGrid: grid,
            glass: { pitch: unit, variation: .16 },
        };
    }
    // At 46 St a five-square-high panel encloses 19 rows of glass.
    // The earlier white frame used 21 rows. Keep its cuts for shared links.
    const { grid } = frame;
    const soldier = !!grid.surround;
    const brick = grid.surround === 'brick';
    const rows = second ? subtitle ? 30 : 38 : grid.rows;
    // The short bricks fit ten courses around a single line
    // and fifteen around two equal lines. A subtitle needs thirteen
    // complete courses, including the square corners, so the exit
    // below it still starts and ends on horizontal joints.
    const field = indSquare * (subtitle ? 6 : second ? 7 : 4);
    const unit = brick && subtitle ? (13 * shortEdge - 2 * indSquare) / rows
        : soldier ? field / rows : indSquare * (subtitle ? 7 : second ? 8 : 5) / (rows + 8);
    const inset = soldier ? indSquare : 4 * unit;
    const cap = subtitle ? 12 : 15, lower = subtitle ? 10 : 15;
    const run = Math.max(first.width * cap, (second?.width ?? 0) * lower) / 16;
    // The 190 tablet spans nine square wall tiles, including its black frame.
    const padding = second ? Math.max(12, grid.padding) : grid.padding;
    const cols = Math.ceil(run - 1e-6) + padding;
    // Round the original name frames in glass columns. At a half-square
    // tie, rounding the border separately can move every saved paint index.
    // The two white surrounds span seventeen squares of wall tile
    // between the uprights. Count five rows of glass per wall square,
    // with 90 columns across the field at 170 St and 88 at 167 St.
    const column = brick ? field / rows * (17 * 5 / grid.columns) : unit;
    const span = soldier ? cols * column + 2 * inset : (cols + 8) * unit;
    const width = Math.round(span / indSquare) * indSquare - 2 * inset;
    const height = rows * unit;
    if (brick) brickSurround(width, height, inset, shortEdge, place);
    else surround(width, height, 0, inset, soldier ? shortEdge : inset, 'outer', place);
    const draw = glassGrid(grid, place, width, rows, unit, column);
    draw(first, cap, second ? 3 + cap / 2 : grid.capCenter ?? rows / 2);
    if (second) draw(second, lower, rows - 3 - lower / 2);
    // On the Concourse the centered strip fills two brick courses.
    const captionGrid = brick ? { ...squares, brickCourse: shortEdge, placement: 'center' as const }
        : frame.exitPlacement ? { ...squares, placement: frame.exitPlacement }
        : soldier ? { ...squares, gap: shortEdge } : squares;
    return { width, height, inset, captionGrid, glass: { pitch: unit } };
}

function glassGrid(
    { alignment, extraColumn, mixed }: GlassField, place: PlaceTile, width: number, rows: number, unit: number, pitch = unit,
) {
    // Midtown and Steinway panels squeeze in an extra column beside ST.
    const across = Math.round(width / pitch) + (extraColumn ? 1 : 0), step = width / across;
    const mix = random(2309);
    for (let y = 0; y < rows; y++) {
        for (let x = 0; x < across; x++) {
            // Brown glass is scattered through the slate at Ely Avenue.
            const fleck = mixed && mix() < .165;
            place(rectangle(x * step, y * unit, step, unit), fleck ? 'accent' : 'field');
        }
    }
    // Snap both runs to a column. A one-column difference in their
    // widths must not move a whole line half a square off the grid.
    return function draw(line: ReturnType<typeof nameLine>, size: number, center: number) {
        const scale = size * unit / 16;
        const length = line.width * size / (15 * indPitch);
        const margin = (across - length) / 2;
        // Some half-column margins arrive just below .5 after scaling.
        // Put the spare column on the left at 14 and 23 Street.
        const column = alignment === 'right' ? Math.round(margin + 1e-6)
            : alignment === 'left' ? Math.floor(margin + 1e-6) : Math.round(margin);
        const x = column * step;
        placeLine(line, line.width * scale / 2, center * unit, scale, (shape, material) =>
            place(shape.map(([u, v]) => [x + u * step / unit, v]), material));
    };
}
