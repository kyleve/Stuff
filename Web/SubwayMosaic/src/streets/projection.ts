import type { Plate } from './plates.ts';
import type { Intersection } from './corner.ts';

// Inches from the pole axis to the painted plane and the near end of the
// sign. The bracket uses these same offsets when it wraps around the post.
export const socket = { end: 2.57, front: .94 };
const radians = Math.PI / 180;

export interface Placement {
    yaw: number;
    x: number;
    y: number;
    z: number;
    side: 'left' | 'right' | 'center';
}

export function projection({ mount, angle }: Intersection, first: Plate[], second: Plate[]) {
    const stacked = mount === 'cap';
    // With no small number above the lower name, the full width of two
    // blades passes in front of the eye at once. Leave the ends clear.
    const wideBelow = stacked && second.length === 1;
    const separation = wideBelow ? 2.35 : .89;
    const distance = 100, pitch = (stacked ? wideBelow ? 8 : 12 : 15) * radians;
    const turn = (angle === 'first' ? 35 : angle === 'second' ? 55 : 45) * radians;
    const top = first[0].y + first[0].height + separation;
    const bottom = -second[0].y - second[0].height - separation;
    // A humpback's mounting slot runs alongside only its lower rectangle.
    const center = (p: Plate) => p.y + (p.height + (p.bracketTop ?? 0)) / 2;
    const poses: [Placement, Placement] = stacked ? [
        { x: -first[0].width / 2, y: top, z: 1.5, yaw: -turn, side: 'center' },
        { x: -second[0].width / 2, y: -separation, z: 1.5, yaw: Math.PI / 2 - turn, side: 'center' },
    ] : [
        { x: socket.end, y: center(first[0]) - 1.6, z: socket.front, yaw: turn, side: 'right' },
        { x: -socket.end - second[0].width, y: center(second[0]) + 1.6, z: socket.front, yaw: turn - Math.PI / 2, side: 'left' },
    ];

    // Project in the same order as the scene graph. Rotating each sign at
    // the pole before tilting the whole post keeps asymmetric names centered
    // without moving the eye or changing their perspective for a new crop.
    let left = Infinity, right = -Infinity, low = -Infinity, high = Infinity;
    function include(x: number, y: number, z: number) {
        const depth = Math.cos(pitch) * z - Math.sin(pitch) * y;
        const scale = distance / (distance - depth);
        const u = x * scale, v = -(Math.cos(pitch) * y + Math.sin(pitch) * z) * scale;
        left = Math.min(left, u);
        right = Math.max(right, u);
        high = Math.min(high, v);
        low = Math.max(low, v);
    }
    for (const [index, plates] of [first, second].entries()) {
        const pose = poses[index];
        const c = Math.cos(pose.yaw), s = Math.sin(pose.yaw);
        for (const plate of plates) {
            for (const x of [pose.x + plate.x, pose.x + plate.x + plate.width]) {
                for (const y of [pose.y - plate.y, pose.y - plate.y - plate.height]) {
                    for (const z of [pose.z - .66, pose.z + .26]) include(x * c + z * s, y, z * c - x * s);
                }
            }
        }
    }
    const bounds = () => ({ x: left - .2, y: high - .2, width: right - left + .4, height: low - high + .4 });
    const box = bounds();
    if (stacked) {
        include(0, top + 2.62, 0);
        include(0, bottom - 2, -1.5);
    }
    return { mount, distance, pitch, poses, top, bottom, box, stage: bounds() };
}

export type Projection = ReturnType<typeof projection>;
