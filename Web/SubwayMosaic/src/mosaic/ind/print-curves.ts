import type { Point, Polygon } from '../../rendering/geometry.ts';

// Each side of a printed counter is one selectable stroke.
export function bowl(cy: number, rx: number, ry: number, hole: number, height = hole, cx = .5) {
    const arc = (side: number, inside: boolean) => Array.from({ length: 19 }, (_, i): Point => {
        const angle = Math.PI * i / 18;
        return [cx + rx * (inside ? hole : 1) * Math.cos(angle), cy + side * ry * (inside ? height : 1) * Math.sin(angle)];
    });
    return [-1, 1].map(side => [...arc(side, false), ...arc(side, true).reverse()]);
}

export function curve(a: Point, b: Point, c: Point, d: Point): Polygon {
    return Array.from({ length: 21 }, (_, i): Point => {
        const t = i / 20, u = 1 - t;
        const at = (k: number) => u ** 3 * a[k] + 3 * u * u * t * b[k] + 3 * u * t * t * c[k] + t ** 3 * d[k];
        return [at(0), at(1)];
    });
}
