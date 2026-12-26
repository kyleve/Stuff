import type { Color, Vector3 } from 'three';
import type { Building } from './buildings.ts';
import type { Faces } from './geometry.ts';
import { randomAt } from './random.ts';

export function defaultEave(height: number) {
    return Math.min(height * 0.81, height > 6.35 ? 5.86 : 3.15);
}

export function profile(house: Building) {
    const { width, depth, height, style, ridge } = house;
    if (ridge) {
        const { eave, across, hip, ridgeOffset } = ridge;
        return { eave, across, hip, ridgeOffset };
    }
    const across = style?.roof !== 'endGable' && style?.roof !== 'endHip';
    const hipped = style ? style.roof === 'hip' || style.roof === 'endHip' :
        width > 13 && depth > 7 && randomAt({ x: house.z, z: house.x })() < 0.42;
    return {
        across, eave: style?.eave ?? defaultEave(height), ridgeOffset: style?.ridgeOffset ?? 0,
        hip: style?.hip ?? (hipped ? Math.min((across ? depth : width) * 0.43, (across ? width : depth) * 0.42) : 0),
    };
}

export interface Pitch {
    width: number;
    depth: number;
    eave: number;
    peak: number;
    roof: Color;
    across?: boolean;
    hip?: number;
    overhang?: number;
    ridgeOffset?: number;
}

type Vertex = (x: number, y: number, z: number) => Vector3;

// Both levels of detail use this roof. The vertex frame runs along the
// ridge. Its transverse axis points to the right on an end gable and
// towards the back on an across-house gable.
export function roofPanels(plan: Pitch, v: Vertex, cover: Faces) {
    const { across, peak, eave, roof, hip = 0, overhang = 0.32 } = plan;
    const half = (across ? plan.depth : plan.width) / 2;
    const end = (across ? plan.width : plan.depth) / 2;
    const edge = half + overhang, tip = end + overhang, ridge = tip - hip;
    const shift = (plan.ridgeOffset ?? 0) * (across ? -1 : 1);
    const rise = peak - eave;
    for (const side of [-1, 1]) {
        const lip = edge * side;
        const winding = side < 0 ? 'reverse' : 'front';
        cover.quad(v(lip, eave, tip), v(lip, eave, -tip), v(shift, peak, -ridge), v(shift, peak, ridge),
            roof, { span: tip, inset: hip / 2 }, Math.hypot(rise, lip - shift) / 2.4, 1, winding);
        if (hip) {
            const top = v(shift, peak, ridge * side);
            cover.quad(v(-edge, eave, tip * side), v(edge, eave, tip * side), top, top,
                roof, edge, Math.hypot(rise, hip) / 2.4, 1, winding);
        }
    }
    return { half, end, edge, tip, shift, rise, overhang };
}
