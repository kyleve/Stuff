import { noise } from '../../rendering/noise.ts';
import type { Tile } from '../layout.ts';
import { indSquare } from './geometry.ts';

export const boards = {
    oak: {
        backSurface: 'oak', seatSurface: 'oak',
        back: '#b46a3b', top: '#edb27f', edge: '#65371d', seat: '#ce8f60', lip: '#b27749', rim: '#fbbe8b',
    },
    dark: {
        backSurface: 'wood', seatSurface: 'wood',
        back: '#714815', top: '#976735', edge: '#331d0d', seat: '#624025', lip: '#50351d', rim: '#956c39',
    },
    worn: {
        backSurface: 'wood', seatSurface: 'wood',
        back: '#c4a47f', top: '#d4bb9a', edge: '#4a3627', seat: '#a0815e', lip: '#836949', rim: '#ceb187',
    },
    rubbed: {
        backSurface: 'rubbedWood', seatSurface: 'wood',
        back: '#4d4035', top: '#a18e75', edge: '#423123', seat: '#87705b', lip: '#493a2d', rim: '#dac294',
    },
    chestnut: {
        backSurface: 'varnishedWood', seatSurface: 'varnishedWood',
        back: '#5e4026', top: '#cfb082', edge: '#392317', seat: '#69452c', lip: '#543520', rim: '#c8b597',
    },
    mahogany: {
        backSurface: 'varnishedWood', seatSurface: 'varnishedWood',
        supports: {
            leg: '#301911', rim: '#432619', end: '#381b11', arm: '#542715', cap: '#bda587',
            upright: 'matteWood', side: 'varnishedWood',
        },
        back: '#975c33', top: '#d69b62', edge: '#381b11', seat: '#6b4226', lip: '#773816', rim: '#ddb490',
    },
    walnut: {
        backSurface: 'scuffedWood', seatSurface: 'matteWood',
        back: '#635746', top: '#8e785b', edge: '#302013', seat: '#302517', lip: '#392611', rim: '#805332',
    },
    flaked: {
        backSurface: 'flakedWood', seatSurface: 'scuffedWood',
        supports: {
            leg: '#513625', rim: '#734e35', end: '#683d26', arm: '#532d1b', cap: '#bc8659',
            upright: 'uprightWood', side: 'wood',
        },
        back: '#875931', top: '#cf9c66', edge: '#421e0b', seat: '#956439', lip: '#ab7640', rim: '#d6ab6c',
    },
    stripped: {
        backSurface: 'scuffedWood', seatSurface: 'scuffedWood',
        back: '#906b42', top: '#b38e61', edge: '#352416', seat: '#5f452a', lip: '#916737', rim: '#bd8e60',
    },
    amber: {
        backSurface: 'wood', seatSurface: 'wood',
        back: '#9c7e5e', top: '#b19173', edge: '#382518', seat: '#977954', lip: '#816644', rim: '#c6a884',
    },
} as const;

export type Boards = (typeof boards)[keyof typeof boards];

export function timberFinish(wood: Boards) {
    return 'supports' in wood ? wood.supports : {
        leg: '#382c1f', rim: '#544633', end: '#4b3926', arm: '#312417', cap: '#e9ddc7',
        upright: 'uprightWood', side: 'matteWood',
    } as const;
}

// The worn patches in the back line up with the dividers.
export const seatWidth = 4.65;
export const fourSeatScale = { width: 1.17, height: 1.4, depth: 1.3, spacing: 7.02 };

// Bend the grain around darker knots and let wear expose
// pale streaks of wood under the varnish.
export function grain(along: number, across: number, wear: number, edge: number) {
    const knot = noise(along * .18, across * .87);
    const v = across + .68 * knot + .21 * noise(.078 * along, .56 * across);
    const rings = noise(.088 * along, 1.68 * v);
    const lines = noise(.48 * along, 6.3 * v);
    const patch = noise(.053 * along, .31 * across);
    // Riders polish the middle of the back and seat. Dark varnish
    // persists in the corners where the boards meet the uprights.
    const dark = Math.max(0, 1 - .36 * edge + .56 * patch);
    const scuff = Math.max(0, lines + rings + .1 * knot + .52 * patch - .31);
    const split = Math.max(0, .76 * rings + lines - .42);
    return 45 * rings + 24 * lines + 18 * knot - 315 * Math.max(0, knot - .32)
        + wear * (134 * patch + 170 * scuff - 222 * split - 114 * dark);
}

// Where the varnish has worn through, the lighter wood underneath
// catches the light. The worn spots follow the seats when an
// edited inscription moves the bench.
// https://commons.wikimedia.org/wiki/File:Fulton_Street_-_Crosstown_Queens_Bound_Platform.jpg
const backs = {
    rubbedWood: { contact: [.237, .071, .309, .083, .022, -.035], spacing: seatWidth * indSquare, contrast: 71 },
    // Four broader seats at Prince. The two central patches have
    // flaked back to bare wood, with dark varnish on the ends.
    // https://commons.wikimedia.org/wiki/File:NYC_Subway_-_Prince_Street_Station_-_Sign_2.jpg
    flakedWood: { contact: [-.146, .073, .209, -.033], spacing: fourSeatScale.spacing * fourSeatScale.width * 4.5, contrast: 74 },
};

export function rubbedVarnish(x: number, y: number, wear: number, surface: keyof typeof backs) {
    const { contact, spacing, contrast } = backs[surface];
    const u = x / spacing;
    const chair = Math.floor(u);
    const across = u - chair - .5 + .34 * noise(6 * chair, 9);
    const vertical = y / indSquare;
    const index = Math.max(0, Math.min(contact.length - 1, chair + contact.length / 2));
    const pressure = contact[index] - 2.35 * across ** 2 - .083 * vertical ** 2;
    const flecks = noise(x * .46, y * 1.08) + noise(x * 1.72, y * 6);
    const bare = pressure + .52 * flecks + .33 * noise(x * .09, y * .12);
    return contrast * Math.min(1, 3 * wear) * Math.max(0, Math.min(1, 9 * (bare + .69 * wear - .236)));
}

// At 46 St, wear spreads along the length of the boards. Sample
// the wall coordinates so the back, seat and lip all wear differently.
// https://commons.wikimedia.org/wiki/File:46th_Street_Station_by_David_Shankbone.jpg
export function scuffedTimber(x: number, y: number, wear: number, grain: number, fleck: number) {
    const scrape = noise(x * .066, y * .173) + .36 * noise(x * .4, y * 3.2);
    const bare = Math.max(0, Math.min(1, 4 * (scrape + .42 * fleck + 1.2 * wear - .42)));
    const split = Math.max(0, .48 * scrape + noise(.33 * x, 4.5 * y) + .6 * fleck - .38);
    return .65 * grain + 23 * fleck + Math.min(1, 3 * wear) * (53 * bare + 217 * split);
}

// The boards are laminated from narrower strips. Each has its
// own growth rings. Fade the fine lines below two pixels per ring.
export function oakGrain(x: number, y: number, pitch: number) {
    const layer = Math.floor(.36 * y);
    const u = x + layer * 47;
    const turn = .49 * noise(.084 * u, .15 * y) + .23 * noise(.14 * u, .36 * y);
    const ridge = 12.24 * (y + turn) + 2 * noise(.18 * u, y);
    const energy = Math.min(1, Math.max(0, (pitch - 2.1) * .26));
    const ring = energy * (18 * Math.sin(ridge) + 7 * Math.cos(2 * ridge) * energy);
    return ring + 28 * noise(0, layer) + 36 * noise(.37 * u, 5 * y);
}

// Along the Spring Street bench the worn varnish at each seat
// breaks up the reflected tube. Follow the projected edge of the
// plank so those marks stay between the dividers at any depth.
// https://commons.wikimedia.org/wiki/File:Spring_St_IND_td_(2018-11-15)_17_-_Underpass.jpg
export function varnish({ shape }: Tile, x: number, y: number, wear: number, rim: number, pitch: number) {
    const [a, b, c, d] = shape;
    const t = Math.min(1, Math.max(0, (y - a[1]) / Math.max(.01, d[1] - a[1])));
    const left = a[0] + (d[0] - a[0]) * t;
    const width = b[0] + (c[0] - b[0]) * t - left;
    const lip = Math.max(0, 1 - Math.abs(rim - .19) / (.22 + .56 / pitch));
    const reflection = Math.max(0, .61 + .74 * noise(.093 * x, y) + .36 * noise(4 * x, y));
    if (width < 4 * indSquare) return (.15 + 1.7 * lip ** 2) * reflection;
    const u = 6 * (x - left) / width;
    const contact = Math.max(0, 1 - 8 * (u - Math.floor(u) - .5) ** 2);
    const scratch = noise(x * 1.8, y * 4.6) + .73 * noise(.1 * x, y * 1.6) + .48 * noise(.16 * x, y * 7);
    const scuffs = Math.max(0, scratch + .29 * contact - .67);
    return 1.28 * lip ** 2 * reflection + 33 * wear * scuffs + .18 * contact * reflection;
}
