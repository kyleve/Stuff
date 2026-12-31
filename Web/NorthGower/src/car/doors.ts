import { Group, Matrix3, Vector3 } from 'three';
import { doorMotion, type Doors } from '../drive/doors.ts';

// Each moving panel is welded in the coordinates of its own saloon.
// Opposite halves of an articulated tram face opposite local directions.
export class SlidingDoor extends Group {
    readonly clearance: number;
    readonly slide: number;

    constructor(clearance: number, slide: number) {
        super();
        this.clearance = clearance;
        this.slide = slide;
    }

    // The native vertices already include scale and the rear half-turn.
    // Distances must use that same basis, without translating the origin.
    travel() {
        const delta = new Vector3(this.clearance, 0, this.slide)
            .applyMatrix3(new Matrix3().setFromMatrix4(this.matrixWorld));
        return { clearance: delta.x, slide: delta.z };
    }
}

export function doorLeaf(parent: Group, clearance: number, slide: number) {
    const leaf = new SlidingDoor(clearance, slide);
    parent.add(leaf);
    return leaf;
}

export function passengerDoors(chassis: Group) {
    const panels: SlidingDoor[] = [];
    chassis.traverse(part => {
        if (part instanceof SlidingDoor) panels.push(part);
    });
    let last: Doors = 'closed';
    return (doors: Doors) => {
        if (doors === last) return;
        last = doors;
        const { clearance, slide } = doorMotion(doors);
        for (const panel of panels) panel.position.set(panel.clearance * clearance, 0, panel.slide * slide);
    };
}
