import { rectangle, type Point, type Polygon } from '../../rendering/geometry.ts';
import { chambersPlate } from './chambers-plate.ts';
import { captionInk } from '../caption.ts';
import { disc, type WallContext, type WallSubject } from './geometry.ts';
import type { Projection } from './perspective.ts';

export type Piers = { depth: number } & (
    | { plate?: 'enamel'; badge: string }
    | { plate: 'side'; badge?: never }
);

// The wide face of each pier points towards the camera. Two rows
// of rivets project from the brighter side facing into the bay.
// https://commons.wikimedia.org/wiki/File:West_4_Street_NYC_Subway.jpg
export function platformPiers(
    { bounds, sign }: WallSubject, view: Projection, paving: number, { depth, badge, plate: signPlate }: Piers,
) {
    const { project, middle, pitch, distance } = view;
    const back = depth - 2.32;
    const width = 2.37;
    // Keep the entire inscription between the inner flanges. The
    // open bay can widen when a longer name replaces the six tiles.
    const half = Math.max(middle - bounds.x, bounds.x + bounds.width - middle);
    const inside = Math.max(13.78, (half / pitch + 2.2) * (1 - back / distance));
    const inner = project(inside, paving, back)[0] - middle;
    const outer = project(inside + width, paving, depth)[0] - middle;
    const foot = project(0, paving, depth)[1];
    const scale = pitch * distance / (distance - depth);
    const height = (foot - sign.y + 18.36 * pitch) / scale;

    function pier(context: WallContext, side: number) {
        const { tile, overhang, badge: text } = context;
        // The foot lies on the pavement, the head on the beam.
        // Interpolate along each vertical so the rivets still span
        // the side plate when a tall edit raises the ceiling.
        const at = (x: number, y: number, z = 0): Point => {
            const [u, base] = project(side * (inside + x), paving, depth - z);
            const cap = sign.y - (18.36 - .57 * z) * pitch;
            return [u, base + (cap - base) * y / height];
        };
        const metal = (piece: Polygon, color: string, level = 1.37) => tile(piece, color, level, 'plaster');
        const front = (x: number, y: number, w: number, h: number, color: string) =>
            metal([at(x, y), at(x + w, y), at(x + w, y + h), at(x, y + h)], color);
        const plate = (z: number, y: number, w: number, h: number, color: string) =>
            metal([at(0, y, z), at(0, y, z + w), at(0, y + h, z + w), at(0, y + h, z)], color);
        const bolt = (p: Point, r: number, paint: string) => {
            metal(disc(p[0], p[1] + .34 * r, r), '#071514', 1.48);
            metal(disc(...p, r * .82), paint, 1.62);
            metal(disc(p[0] - side * .25 * r, p[1] - .39 * r, r * .42), '#94a597', 1.7);
        };

        // Both CHMBRS plates face the track. Their narrow black
        // capitals sit between the two rows of rivets on gray steel.
        if (signPlate === 'enamel') {
            overhang([at(0, 0), at(width, 0), at(width, .17), at(0, .17)],
                '#45414a', 1.1, { kind: 'ledge', reach: pitch * .43, floor: foot, light: 'diffuse' });
            front(0, 0, width, height, '#747583');
            front(.05, .04, width - .1, height - .04, '#bec1d8');
            front(.022, .063, .055, height - .063, '#d1cfd9');
            plate(0, 0, 2.32, height, side > 0 ? '#dddde8' : '#b0aeca');
            for (let y = .53; y < height - .19; y += 1.08) {
                for (const x of [.258, width - .258]) bolt(at(x, y), .089 * scale, '#7b8094');
            }
            const w = 2.14 * scale;
            const x = at(width / 2, 0)[0] - w / 2;
            chambersPlate(context, x, sign.y - 5.58 * pitch, w, text || badge);
            return;
        }

        // The shoe meets the paving slightly closer than the side
        // plate. The contact shadow follows the projecting foot.
        const toe = 2.19;
        overhang([at(0, 0, 2.32), at(0, 0), at(width, 0), at(width, toe), at(0, toe), at(0, toe, 2.32)],
            '#0a1916', 1.1, { kind: 'ledge', reach: pitch * .27, floor: foot });
        // The blue columns at Jay Street have a plain recessed
        // face. The nameplate is edge-on from across the track.
        // https://commons.wikimedia.org/wiki/File:Jay_Street_Metrotech_Station_002.jpg
        if (signPlate === 'side') {
            plate(0, 0, 2.32, height, '#313844');
            plate(.08, .02, .113, height - .04, '#465264');
            plate(.24, height - 10.81, 1.86, 2.98, '#232323');
            plate(.24, height - 8.27, 1.86, .078, '#c6c2b7');
            front(0, 0, width, height, '#212838');
            front(.16, toe, width - .32, height - toe, '#171b28');
            front(.46, toe, width - .62, height - toe, '#343e56');
            front(width - .165, toe, .089, height - toe, '#414c63');
            front(0, 0, width, toe, '#303950');
            metal([at(.16, toe), at(width - .16, toe), at(width - .16, toe, .97), at(.16, toe, .97)], '#575864');
            for (const [u, v, size] of [[.26, .57, .036], [1.08, .24, .082], [1.35, .193, .057], [1.74, .269, .072], [1.92, .421, .05]]) {
                metal(disc(...at(u, v), size * scale), '#9b856d', 1.56);
            }
            return;
        }
        const flank = side > 0 ? '#45695a' : '#4d695b';
        plate(0, 0, 2.32, height, '#122624');
        plate(.08, .09, 2.13, height - .13, flank);
        plate(.1, 0, 2.1, toe + .17, '#204738');
        plate(.08, height - 5.47, 2.13, 5.45, '#67776d');
        plate(.07, .07, .09, height - .07, '#788b78');
        // Looking into the channel we see the recessed web, a
        // shaded return and a bevel catching the overhead lamps.
        front(0, 0, width, height, '#28393b');
        front(.2, toe, 1.14, height - toe, '#273934');
        front(1.34, toe, .065, height - toe, '#354a42');
        front(1.41, toe, .68, height - toe, '#223234');
        front(.02, toe, .08, height - toe, '#3a5148');
        front(width - .2, toe, .14, height - toe, '#243b34');
        front(0, 0, width, toe, '#203932');
        front(0, -.013, width, .139, '#0e1d17');
        front(.1, .085, .035, toe - .2, '#52695b');
        metal([at(.12, toe), at(width - .13, toe), at(width - .13, toe, .64), at(.12, toe, .64)], '#213e32');
        front(0, toe - .09, width, .056, '#4c6251');
        for (let y = .47; y < height - .22; y += .94) {
            for (const z of [.55, 1.78]) bolt(at(0, y, z), .093 * scale, '#293e34');
            if (y > toe) {
                bolt(at(.44, y), .071 * scale, '#192e27');
                bolt(at(1.88, y), .063 * scale, '#0c1b19');
            }
        }

        const top = sign.y - 6.35 * pitch;
        const left = middle + (side < 0 ? -inner - 2.16 * pitch : inner) - .09 * pitch;
        const box = (x: number, y: number, w: number, h: number, color: string) =>
            metal(rectangle(left + x * pitch, top + y * pitch, w * pitch, h * pitch), color, 1.78);
        box(0, .08, 2.46, 6.12, '#15211c');
        if (side < 0) {
            box(0, 0, 2.38, 6, '#363639');
            box(0, 1.08, 2.38, .076, '#eeeeea');
            const label = text || badge;
            const size = 2.18 / label.length;
            Array.from(label).forEach((key, i) => {
                for (const mark of captionInk(key, { style: 'ind' })) {
                    metal(mark.map(([x, y]) => [left + (.1 + size * (i + x)) * pitch,
                        top + (1.36 + 2.27 * y) * pitch]), '#f4ead6', 1.85);
                }
            });
        } else {
            box(.02, 0, 2.26, 5.94, '#fff4df');
            box(.02, 0, 2.26, .41, '#323136');
            for (const y of [.81, 1.11, 2.94, 3.41, 3.63, 3.85, 4.81]) box(.23, y, 1.52, .065, '#282129');
            box(.23, 1.87, 1.4, .26, '#533333');
            metal(disc(left + 1.85 * pitch, top + .97 * pitch, .2 * pitch), '#b65017');
        }
    }

    return {
        inner, outer, bottom: foot,
        draw(context: WallContext) {
            const { crop, tile } = context;
            const cap = (y: number, h: number, color: string) =>
                tile(rectangle(middle - outer, sign.y + y * pitch, 2 * outer, h * pitch), color, 1.1, 'plaster');
            cap(-21.2, 4.82, '#171919');
            cap(-21, 3.92, '#3c342e');
            cap(-17.31, .13, '#9b8d77');
            cap(-16.82, .27, '#60584b');
            for (const side of [-1, 1]) {
                if (middle + Math.min(inner * side, outer * side) > crop.x + crop.width ||
                    middle + Math.max(inner * side, outer * side) < crop.x) continue;
                pier(context, side);
            }
        },
    };
}
