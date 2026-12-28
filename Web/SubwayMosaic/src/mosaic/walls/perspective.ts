import type { Point } from '../../rendering/geometry.ts';
import type { WallSubject } from './geometry.ts';

// The tablet stays on the wall plane. Ribs overhead and objects
// standing on the paving converge on the same point in that plane.
export const eye = 7.5;

export type PlatformView = {
    distance: number;
    paving: string;
    light?: 'diffuse';
    // Measure the axis of the view from the middle of the tablet.
    // An asymmetric view can still have a standing observer.
    across?: number;
} & (
    // A standing observer on the near platform moves with its floor.
    | { eyeHeight?: number; down?: never }
    // A fixed horizon in a rectified photograph is measured
    // down from the top edge of the name tablet.
    | { down: number; eyeHeight?: never }
);

// Measure columns from the tablet center, heights from the paving
// and depth towards the viewer. All three are in wall squares.
export function platformView({ sign }: WallSubject, floor: number, pitch: number, view: PlatformView) {
    const middle = sign.x + sign.width / 2 + (view.across ?? 0) * pitch;
    const horizon = view.eyeHeight === undefined ? sign.y + (view.down ?? eye) * pitch : floor - view.eyeHeight * pitch;
    const { distance } = view;
    function project(x: number, height: number, depth: number): Point {
        const scale = distance / (distance - depth);
        return [middle + x * pitch * scale, horizon + (floor - horizon - height * pitch) * scale];
    }
    return { ...view, middle, horizon, pitch, project };
}

export type Projection = ReturnType<typeof platformView>;
