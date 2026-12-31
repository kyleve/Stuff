import { canFollowTracks, vehicles, type Vehicle } from '../car/vehicles.ts';
import { board } from '../rail/journey.ts';
import { runningGear } from '../rail/runningGear.ts';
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

export type RailMode = 'tracks' | 'free';

export function startAt(pose: Pose, vehicle: Vehicle, mode: RailMode): Car {
    if (mode === 'tracks' && canFollowTracks[vehicle]) {
        const journey = board(pose, vehicles[vehicle].length);
        const placement = runningGear(journey, vehicle);
        return { ...parked(placement.pose, vehicle), journey, rig: placement.rig };
    }
    const space = clearSpace(pose, vehicle) ?? clearSpace(laneStart(nearestRoad(pose)), vehicle) ?? home;
    return parked(space, vehicle);
}

export function changeVehicle(car: Car, vehicle: Vehicle, mode: RailMode) {
    const guided = mode === 'tracks' && canFollowTracks[vehicle];
    if (vehicle === car.vehicle && guided === !!car.journey) return car;
    const next = startAt(car, vehicle, mode);
    next.trip = car.trip;
    return next;
}
