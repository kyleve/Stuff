import { highways, prince } from './highways.ts';
import { crossSection } from './laneProfile.ts';
import { barriers, distance, mix, nearestRoad, offset, segments, type Pose, type Road } from './roads.ts';

// A junction can belong to several streets. Keep the original projection so a
// click on one approach can't snap to a perpendicular lane on a second pass.
export function laneStart(centre: Pose & { road: Road }): Pose {
    // A click beyond the map projects to the road closure itself. Start inside
    // the barrier facing back towards town so the car can leave immediately.
    const end = barriers.find(wall => wall.approaches[0].road === centre.road && distance(wall, centre) < 10);
    if (end) {
        const { road, outward } = end.approaches[0];
        return { ...offset(end, outward, road.width / 4, 7), heading: outward };
    }
    const { heading, road } = centre;
    // Leave the car on the chosen approach, clear of the cross street's centreline.
    const fromStart = distance(centre, road.points[0]);
    const toEnd = distance(centre, road.points.at(-1)!);
    const forward = Math.max(0, 6 - fromStart) - Math.max(0, 6 - toEnd);
    let right = road.width / 4;
    if (road.name === prince) {
        const s = highways.prince.metres(centre) + forward;
        const lane = crossSection(highways.prince, s);
        // The northbound through lane stays beside the east edge as
        // the left pocket opens and becomes a painted island.
        if (lane.showRight) right = lane.whiteRight - 1.88;
        else right = Math.max(right, lane.yellowRight + 1.82);
    }
    return { ...offset(centre, heading, right, forward), heading };
}

// Start a few metres before the double garage so the approach, house
// and next bend are all in view before the camera swings behind the car.
export const home = laneStart(nearestRoad({ x: -2.2, z: 13.5 }));

// Starting halfway along a street's longest straight leaves room to set off
// before a bend or junction. The same straight has space for its map label.
const straights = new Map<string, typeof segments[number]>();
for (const segment of segments) {
    const name = segment.road.name;
    if (name !== 'Turn Lane' && segment.length > (straights.get(name)?.length ?? 0)) {
        straights.set(name, segment);
    }
}
export const destinations = Array.from(straights.values(), ({ a, b, road, length, heading }) => ({
    name: road.name,
    pose: road.name === 'Michelangelo Court' ? home : laneStart({ ...mix(a, b, 0.5), heading, road }),
    label: length > 330 ? { centre: mix(a, b, 0.5), angle: Math.atan((b.z - a.z) / (b.x - a.x)) } : undefined,
})).sort((a, b) => a.name.localeCompare(b.name));
