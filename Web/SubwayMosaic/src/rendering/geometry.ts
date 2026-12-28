export type Point = [number, number];
export type Polygon = Point[];
export type Material =
    | 'wall' | 'outer' | 'rim' | 'trim' | 'accent' | 'field' | 'letter'
    | 'ink' | 'caption' | 'print' | 'ivory' | 'orange' | 'gold' | 'ocean' | 'sky' | 'leaf' | 'coral' | 'ochre' | 'umber' | 'porcelain';
// Printed polygons use local coordinates from 0 to 1 on a four-corner face.
export type PlaceTile = (shape: Polygon, material: Material, elevation?: number, print?: Polygon[]) => void;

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

// Keep cuts and surface variation repeatable across the preview and both exports.
export function random(seed: number): () => number {
    return () => {
        seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0;
        return seed / 4294967296;
    };
}
