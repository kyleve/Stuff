import { vehicles, type Vehicle } from '../car/vehicles.ts';
import { coupled, type Articulation } from '../drive/articulation.ts';
import { bearing, distance, mix, offset, type Pose } from '../world/roads.ts';
import { onTrack, type Journey } from './journey.ts';
import { wrapped } from './network.ts';

// Wheelbases and links are rigid chords. On a bend a truck must travel
// a little farther along the rails to keep the distance between pins.
export function runningGear(run: Journey, vehicle: Vehicle): { pose: Pose; rig: Articulation } {
    const { hinges, wheelbase } = vehicles[vehicle];
    const half = wheelbase / 2;
    if (!hinges) {
        let span = half;
        let front = onTrack(run, span), rear = onTrack(run, -span);
        for (let step = 0; step < 3; step++) {
            const error = half - distance(front, rear) / 2;
            if (Math.abs(error) < 0.0001) break;
            span += error;
            front = onTrack(run, span);
            rear = onTrack(run, -span);
        }
        const heading = bearing(rear, front);
        return {
            pose: { ...mix(front, rear, 0.5), heading },
            rig: {
                track: [],
                front: coupled(null, half, 1, wrapped(front.heading - heading), 0),
                rear: coupled(null, half, -1, wrapped(rear.heading - heading), 0),
            },
        };
    }
    const pose = onTrack(run);
    const { inner, outer } = hinges.link ?? { inner: 0, outer: half };
    function end(side: number) {
        const pin = offset(pose, pose.heading, 0, inner * side);
        let span = half;
        let truck = onTrack(run, span * side);
        let joint = offset(truck, truck.heading, 0, (outer - half) * side);
        for (let step = 0; step < 3; step++) {
            const error = outer - inner - distance(pin, joint);
            if (Math.abs(error) < 0.0001) break;
            span += error;
            truck = onTrack(run, span * side);
            joint = offset(truck, truck.heading, 0, (outer - half) * side);
        }
        const chord = side === 1 ? bearing(pin, joint) : bearing(joint, pin);
        return coupled(hinges, half, side, wrapped(truck.heading - pose.heading), wrapped(chord - pose.heading));
    }
    return { pose, rig: { track: [], front: end(1), rear: end(-1) } };
}
