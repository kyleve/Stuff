import { vehicles, type Vehicle } from '../car/vehicles.ts';
import { blocked } from '../world/neighbourhood.ts';
import { nearestRoad, offset, type Pose } from '../world/roads.ts';
import { home, laneStart } from '../world/starts.ts';
import { unfolded } from './articulation.ts';
import { fits, parked, type Car } from './car.ts';

// A legal parking place for a GT can put a subway car across a road
// closure or through a house. Try along the same heading before moving
// to the closest street. The home start is checked for every vehicle.
function clearSpace(pose: Pose, vehicle: Vehicle) {
    if (fits(pose, vehicle, blocked, unfolded)) return pose;
    const { heading } = pose;
    for (let d = 1; d <= vehicles[vehicle].length; d++) {
        for (const step of [d, -d]) {
            const candidate = { ...offset(pose, heading, 0, step), heading };
            if (fits(candidate, vehicle, blocked, unfolded)) return candidate;
        }
    }
}

export function startAt(pose: Pose, vehicle: Vehicle) {
    const space = clearSpace(pose, vehicle) ?? clearSpace(laneStart(nearestRoad(pose)), vehicle) ?? home;
    return parked(space, vehicle);
}

export function changeVehicle(car: Car, vehicle: Vehicle) {
    if (vehicle === car.vehicle) return car;
    const next = startAt(car, vehicle);
    next.trip = car.trip;
    return next;
}
