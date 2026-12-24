import { bridges, crossingAt } from './bridges.ts';
import { hallLot } from './recreationSite.ts';
import { schoolLot } from './schoolSite.ts';
import { lotAt, plazaLot, storeLot } from './parking.ts';
import { nearestRoad, type Point } from './roads.ts';
import { destinations, laneStart } from './starts.ts';
import { signalStart } from './traffic.ts';
import { waterwayAt } from './waterways.ts';

const lookout = bridges.find(b => nearestRoad(b).road.name === 'Roger Stevens Drive')!;
export const creekStart = {
    name: 'Stevens Creek', letter: '≈', pose: laneStart(nearestRoad(lookout)),
};
export const pins = [storeLot, schoolLot, creekStart, hallLot];
export const starts = [...pins, signalStart, plazaLot, ...destinations].map(site => ({
    name: site.name, pose: site.pose, pin: 'letter' in site ? site.letter : undefined,
}));

export function locationName(p: Point) {
    const span = crossingAt(p);
    if (span) return waterwayAt(span.bridge) || nearestRoad(p).road.name;
    return lotAt(p)?.location ?? nearestRoad(p).road.name;
}
