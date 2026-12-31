import type { Group } from 'three';
import { sides } from './parts.ts';

interface TruckGeometry {
    radius: number;
    scale: number;
    // Distances from vehicle centre to truck, then from truck to axle.
    truck: number;
    axle: number;
}

// The two trucks counter-steer beneath a single rigid body. Metal uses
// these same pivot names to spin each axle inside its own turning frame.
export function rigidTrucks(root: Group, geometry: TruckGeometry, frame: Group, wheel: Group) {
    const trucks = sides.map(s => {
        const truck = frame.clone();
        truck.name = s < 0 ? 'Front truck' : 'Rear truck';
        truck.position.set(0, geometry.radius, s * geometry.truck);
        const axles = sides.map(t => {
            const axle = wheel.clone();
            axle.name = truck.name + (t < 0 ? ' leading' : ' trailing');
            axle.position.z = t * geometry.axle;
            truck.add(axle);
            return axle;
        });
        root.add(truck);
        return { truck, axles, s };
    });
    return (steer: number, travel: number) => {
        for (const { truck, axles, s } of trucks) {
            truck.rotation.y = s * steer;
            for (const axle of axles) axle.rotation.x = -travel / (geometry.radius * geometry.scale);
        }
    };
}
