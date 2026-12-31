import { rails } from '../rail/network.ts';
import { vehicles } from '../car/vehicles.ts';
import { bridges } from '../world/bridges.ts';
import { buildings, structures } from '../world/buildings.ts';
import { fields } from '../world/fields.ts';
import { starts } from '../world/locations.ts';
import { drivingClearance, margins } from '../world/margins.ts';
import { poleSites, smallStructures, yardObstacles } from '../world/neighbourhood.ts';
import { parkingLots } from '../world/parking.ts';
import { turnApron } from '../world/refuges.ts';
import { drivingBounds, merges, mix, roads, segments, type Point } from '../world/roads.ts';
import { destinations, home, roadClosures, throughLaneStart } from '../world/starts.ts';
import { northGower } from '../world/sun.ts';
import { crossing, signalCycle } from '../world/traffic.ts';
import { aprons } from '../world/turns.ts';
import { slabs } from '../world/walkways.ts';
import { waterways } from '../world/waterways.ts';

const point = ({ x, z }: Point) => [x, z];
const path = (line: Point[]) => line.map(point);

function obstacle(site: Point & { width: number; depth: number; yaw: number; radius?: number }) {
    return { center: point(site), width: site.width, depth: site.depth, yaw: site.yaw, radius: site.radius };
}

export function survey() {
    const drives = buildings.flatMap(h => h.drive ?? []);
    return {
        vehicles, rails, home, origin: northGower, bounds: drivingBounds, signalCycle, crossing: point(crossing),
        starts,
        labels: destinations.flatMap(({ name, label }) =>
            label ? [{ name, center: point(label.centre), angle: label.angle }] : []),
        // Keep lane starts with the exact segment that owns them. A tap
        // at a junction must choose the road before the nearest sample.
        drivingClearance,
        roads: roads.map(road => ({
            name: road.name, width: road.width, circle: road.circle,
            barriers: roadClosures.filter(c => c.road === road).map(({ center, radius, restart }) =>
                ({ center: point(center), radius, restart })),
            segments: segments.filter(part => part.road === road).map(({ a, b, heading, length }) => {
                const count = Math.ceil(length / 2);
                const samples = Array.from({ length: count }, (_, i) =>
                    throughLaneStart({ ...mix(a, b, (i + 0.5) / count), road, heading }));
                return { a: point(a), b: point(b), starts: samples };
            }),
        })),
        strips: [
            ...drives.flatMap(d => d.paths.map(line => ({ width: d.width, path: path(line) }))),
            ...aprons.map(a => ({ width: 2 * drivingClearance, path: path([...a.edge, a.edge[0]]) })),
        ],
        merges: merges.map(r => ({ width: r.width + 2 * drivingClearance, path: path(r.points) })),
        buildings: [...structures, ...smallStructures].map(obstacle),
        yard: yardObstacles.map(obstacle), poles: poleSites.map(point), bridges,
        paving: [...margins.map(m => m.edge), ...aprons.map(a => a.edge), turnApron,
            ...drives.map(s => s.apron).filter(p => p.length > 2)].map(path),
        walkways: slabs.map(s => ({ corners: s.corners.map(p => [p.x, p.z, p.rise]), island: s.island })),
        lots: parkingLots.map(lot => ({ name: lot.location, outline: path(lot.edge), islands: lot.islands?.map(path) ?? [] })),
        waterways: waterways.map(({ name, banks }) => ({ name, banks: banks.map(ring => ring.map(p => [p.x, p.z, p.y])) })),
        fields: fields.map(({ code, rings }) => ({ code, rings })),
    };
}
