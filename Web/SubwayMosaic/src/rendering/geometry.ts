export type Point = [number, number];
export type Polygon = Point[];
export type Material =
    | 'wall' | 'outer' | 'rim' | 'trim' | 'accent' | 'field' | 'letter'
    | 'ink' | 'mortar' | 'caption' | 'print' | 'ivory' | 'orange' | 'gold' | 'ocean' | 'sky' | 'leaf' | 'coral' | 'ochre' | 'umber' | 'porcelain' | 'slate' | 'yellow';

// Each glass joint spans a fraction of the distance between pieces.
export type Glass = { pitch: number; joint: number };
export function glassTile(pitch: number, joint = .088): Glass {
    return { pitch, joint };
}

// Printed polygons use local coordinates from 0 to 1 on a four-corner face.
export type TileFace = { print: Polygon[] } | { glass: Glass } | { cast: true | 'faience' } | { ceramicJoint: number } | { troweled: true };
export type PlaceTile = (shape: Polygon, material: Material, elevation?: number, face?: TileFace) => void;

export interface Glyph {
    width: number;
    face: Polygon[];
    outline: Polygon[];
}

export function rectangle(x: number, y: number, width: number, height: number): Polygon {
    return [
        [x, y],
        [x + width, y],
        [x + width, y + height],
        [x, y + height],
    ];
}

// Each long edge meets two shorter edges in the neighboring course.
// Cut it at their joint before perturbing the corners. Otherwise the
// three vertices can move apart and leave a dark crack across a brick.
export function brick(x: number, y: number, w: number, h: number, upright = false): Polygon {
    const right = x + w, bottom = y + h;
    if (upright) {
        const mid = y + h / 2;
        return [[x, y], [right, y], [right, mid], [right, bottom], [x, bottom], [x, mid]];
    }
    const mid = x + w / 2;
    return [[mid, y], [right, y], [right, bottom], [mid, bottom], [x, bottom], [x, y]];
}

// A thin painted line follows the bends in its path. Keep the same
// width on steep and horizontal stretches, including at small sizes.
export function penStrokes(path: Polygon, width: number): Polygon[] {
    const cuts: Polygon[] = [];
    for (let i = 1; i < path.length; i++) {
        const [a, b] = path[i - 1], [x, y] = path[i];
        const length = Math.hypot(x - a, y - b);
        if (!length) continue;
        const r = width / (2 * length);
        const u = (b - y) * r, v = (x - a) * r;
        cuts.push([[a + u, b + v], [x + u, y + v], [x - u, y - v], [a - u, b - v]]);
    }
    return cuts;
}

// Keep cuts and surface variation repeatable across the preview and both exports.
export function random(seed: number): () => number {
    return () => {
        seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0;
        return seed / 4294967296;
    };
}

// Both edges of a stroke are drawn independently. The diagonal cuts
// at the tips and the changing weight around a bend survive at any zoom.
export function curve(x: number, y: number, a: number, b: number, c: number, d: number, u: number, v: number): Polygon {
    return Array.from({ length: 17 }, (_, i): Point => {
        const t = i / 16, s = 1 - t;
        return [
            s ** 3 * x + 3 * s * t * (s * a + t * c) + t ** 3 * u,
            s ** 3 * y + 3 * s * t * (s * b + t * d) + t ** 3 * v,
        ];
    });
}
