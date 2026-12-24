import { front, rear, wheelbase } from '../car/dimensions.ts';
import { bridges } from '../world/bridges.ts';
import { buildings, structures } from '../world/buildings.ts';
import { fields } from '../world/fields.ts';
import { pins } from '../world/locations.ts';
import { margins } from '../world/margins.ts';
import { poleSites, smallStructures, yardObstacles } from '../world/neighbourhood.ts';
import { parkingLots, plazaLot } from '../world/parking.ts';
import { turnApron } from '../world/refuges.ts';
import { barriers, drivingBounds, merges, mix, roads, segments, type Point } from '../world/roads.ts';
import { destinations, home, laneStart } from '../world/starts.ts';
import { northGower } from '../world/sun.ts';
import { crossing, signalCycle, signalStart } from '../world/traffic.ts';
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
        front, rear, wheelbase, home, origin: northGower, bounds: drivingBounds, signalCycle, crossing: point(crossing),
        starts: [...pins, signalStart, plazaLot, ...destinations].map(({ name, pose }, i) =>
            ({ name, pose, pin: pins[i]?.letter })),
        roads: roads.map(({ name, width, points, circle }) => ({ name, width, path: path(points), circle })),
        // Sample the real lane planner, including turn pockets on Prince
        // of Wales and the safe inward-facing starts at road closures.
        resets: segments.flatMap(({ road, a, b, heading, length }) => {
            const count = Math.ceil(length / 2);
            return Array.from({ length: count }, (_, i) => {
                const center = mix(a, b, (i + 0.5) / count);
                return { center: point(center), pose: laneStart({ ...center, road, heading }) };
            });
        }),
        strips: [
            ...drives.flatMap(d => d.paths.map(line => ({ width: d.width, path: path(line) }))),
            ...merges.map(r => ({ width: r.width + 0.7, path: path(r.points) })),
        ],
        barriers: barriers.map(b => ({ center: point(b), heading: b.approaches[0].outward })),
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
