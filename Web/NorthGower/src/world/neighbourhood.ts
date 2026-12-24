import bridges from './data/bridges.json' with { type: 'json' };
import outlines from './data/buildings.json' with { type: 'json' };
import inventory from './data/trees.json' with { type: 'json' };
import lights from './data/lights.json' with { type: 'json' };
import { barriers, bearing, clamp, distance, mix, nearestRoad, nearPavement, offset, roads, type Point, type Pose } from './roads.ts';

export function randomAt(point: Point) {
    let state = Math.imul(Math.round(point.x * 100), 73856093) ^ Math.imul(Math.round(point.z * 100), 19349663);
    return () => {
        state = (Math.imul(1664525, state) + 1013904223) >>> 0;
        return state / 4294967296;
    };
}

type Building = typeof outlines[number];
export function yard(house: Building, x: number, z: number) {
    return {
        x: house.x + Math.cos(house.yaw) * x + Math.sin(house.yaw) * z,
        z: house.z - Math.sin(house.yaw) * x + Math.cos(house.yaw) * z,
    };
}

function driveway(house: Building) {
    if (house.width <= 11 || house.depth <= 6 || nearestRoad(house).distance >= 62) return;
    const door = (randomAt(house)() > 0.5 ? 1 : -1) * (house.width / 2 - 3.6);
    const front = yard(house, door, house.depth / 2);
    const kerb = nearestRoad(front);
    const setback = kerb.distance - kerb.road.width / 2;
    if (setback <= 3) return;
    return {
        door, front, kerb: mix(kerb, front, (kerb.road.width / 2 - 0.2) / kerb.distance),
        width: house.width > 16 ? 5.5 : 3.6,
    };
}

export const lots = outlines.map(house => ({ ...house, drive: driveway(house) }));

export type Lot = typeof lots[number];
export const lamps = lights.filter(p => !nearPavement(p, 0.4));

// The survey includes public trees. Supplement private gardens and windbreaks
// separately so changing one house doesn't reshuffle an entire street.
type Tree = typeof inventory[number];
export const trees: Tree[] = [];
function inside(p: Point, h: Building, clearance: number) {
    const x = p.x - h.x, z = p.z - h.z;
    if (Math.abs(x) + Math.abs(z) > h.width + h.depth + clearance * 2) return false;
    return Math.abs(x * Math.cos(h.yaw) - z * Math.sin(h.yaw)) < h.width / 2 + clearance &&
        Math.abs(x * Math.sin(h.yaw) + z * Math.cos(h.yaw)) < h.depth / 2 + clearance;
}

export function clearOfBuildingsAndDrives(p: Point) {
    for (const h of lots) {
        if (inside(p, h, 1.2)) return false;
        if (!h.drive || (h.x - p.x) ** 2 + (h.z - p.z) ** 2 > 95 ** 2) continue;
        const { front, kerb, width } = h.drive;
        const dx = front.x - kerb.x, dz = front.z - kerb.z;
        const t = clamp(((p.x - kerb.x) * dx + (p.z - kerb.z) * dz) / (dx * dx + dz * dz), 0, 1);
        if (distance(p, mix(kerb, front, t)) < width / 2 + 0.65) return false;
    }
    return true;
}

function plant(t: Tree) {
    if (!nearPavement(t, 1.3) && clearOfBuildingsAndDrives(t)) trees.push(t);
}
inventory.forEach(plant);
// The full-grown canopy here is mostly on private lots outside the inventory.
for (const [x, z, height] of [
    [-14, 28, 17], [-21, 1, 15], [13, 18, 15], [13, -23, 9],
    [20, -28, 14], [-7, -8, 10], [3, -38, 13], [31, -44, 16], [2, -63, 18],
    [30, -18, 16], [42, -21, 11], [18, -48, 10], [-26, -7, 12],
]) plant({ x, z, height, evergreen: false });
for (let i = 0; i < 23; i++) {
    const p = { x: 21 + i * 1.38, z: -13.5 - i * 0.42 };
    plant({ ...p, height: 3.1 + randomAt(p)() * 1.2, evergreen: true });
}
for (const house of lots) {
    const random = randomAt(house);
    if (house.drive) {
        const { front, kerb } = house.drive;
        const length = distance(front, kerb);
        for (const side of [-1, 1]) {
            if (length < 8 || random() < 0.27) continue;
            const planting = mix(kerb, front, 0.15 + random() * 0.51);
            const p = offset(planting, bearing(kerb, front), side * (5.6 + random() * 4.5));
            plant({ ...p, height: 7 + random() * 11, evergreen: random() < 0.23 });
        }
    }
    if (house.width < 8) continue;
    const count = 2 + Math.floor(random() * 4);
    for (let i = 0; i < count; i++) {
        const p = yard(house, (random() - 0.5) * (house.width + 18), -house.depth / 2 - 5 - random() * 12);
        plant({ ...p, height: 10 + random() * 13, evergreen: random() < 0.35 });
    }
}

// Approximate tree lines around the fields, including the wooded creek south of the court.
const belts = [
    [[-310, 332], [-128, 266], [32, 243], [172, 156], [245, 6], [460, -112], [586, -463], [841, -545], [940, -770]],
    [[-290, -120], [-196, -190], [22, -315], [163, -143], [315, 31]],
    [[-298, 175], [-419, -38], [-550, -218], [-580, -302]],
    [[-250, -248], [-689, 12], [-733, 180]],
    [[-168, -643], [76, -415], [290, -286], [544, -340]],
    [[-520, -735], [-935, -486], [-1350, -366]],
    [[-254, -8], [-205, 118], [-118, 239]],
    [[-800, 832], [-468, 612], [-75, 379], [277, 163], [640, -14]],
    [[160, 885], [365, 772], [715, 900], [1240, 634], [1310, 331]],
    [[-245, -1570], [-297, -1272], [-634, -1102], [-835, -1406]],
    [[-27, -1582], [282, -1290], [590, -1459], [708, -1323]],
    [[220, -1164], [344, -922], [455, -714], [568, -555]],
    [[-1007, -1445], [-780, -1189], [-578, -922], [-404, -701]],
    [[-679, -786], [-810, -633], [-1210, -422], [-1560, -793]],
    [[-1520, -80], [-1354, 201], [-1108, 404], [-810, 569]],
    [[-1324, 976], [-1112, 812], [-839, 699], [-561, 540]],
    [[-1340, 1154], [-1351, 1330], [-1587, 1480]],
    [[-1102, 1650], [-951, 1494], [-890, 1346], [-644, 1010]],
    [[-280, 1378], [142, 1170], [478, 1015]],
    [[942, 499], [1124, 666], [1412, 610], [1544, 879]],
    [[88, 552], [238, 464], [468, 355], [596, 287], [647, 408]],
    [[535, 64], [352, 179], [241, 250], [111, 182]],
    [[550, -149], [725, -260], [853, -67], [977, 97]],
    [[812, -802], [1086, -945], [1371, -1138]],
    [[1351, -510], [1498, -295], [1604, -205]],
];
for (const line of belts) {
    for (let i = 1; i < line.length; i++) {
        const a = { x: line[i - 1][0], z: line[i - 1][1] };
        const b = { x: line[i][0], z: line[i][1] };
        const random = randomAt(a);
        for (let d = 0; d < distance(a, b); d += 3 + random() * 5) {
            const p = offset(a, bearing(a, b), random() * 12 - 6, d);
            plant({ ...p, height: 8 + random() * 12, evergreen: random() < 0.32 });
        }
    }
}

// The hydro lines are scenery. Carry the pole spacing over short survey
// segments so a bend does not grow an extra pole for every chord.
export const hydro = roads.filter(road => road.width >= 8).flatMap(road => {
    const poles: (Pose & { previous?: Pose })[] = [];
    let next = 16;
    for (let i = 1; i < road.points.length; i++) {
        const a = road.points[i - 1], b = road.points[i];
        const length = distance(a, b);
        const heading = bearing(a, b);
        for (; next < length; next += 39) {
            const p = offset(a, heading, road.width / 2 + 3.75, next);
            if (nearPavement(p, 2.4) || !clearOfBuildingsAndDrives(p)) continue;
            if (lamps.some(l => distance(l, p) < 4) || trees.some(t => distance(t, p) < 2.4)) continue;
            const previous = poles.at(-1);
            poles.push({ ...p, heading, previous: previous && distance(p, previous) < 81 ? previous : undefined });
        }
        next -= length;
    }
    return poles;
});

// Test the car's three overlapping discs against nearby trunks and oriented house walls.
// The map margin keeps the car within the modelled neighbourhood even across open fields.
export function blocked(p: Point) {
    if (p.x < -1512 || p.x > 1522 || p.z < -1612 || p.z > 1662) return true;
    for (const bridge of bridges) {
        const x = p.x - bridge.x, z = p.z - bridge.z;
        if (Math.abs(x) + Math.abs(z) > bridge.length) continue;
        const across = x * Math.cos(bridge.heading) + z * Math.sin(bridge.heading);
        const along = x * Math.sin(bridge.heading) - z * Math.cos(bridge.heading);
        if (Math.abs(along) < bridge.length / 2 + 0.7 &&
            Math.abs(Math.abs(across) - (bridge.width / 2 + 0.48)) < 0.79) return true;
    }
    for (const wall of barriers) {
        const angle = wall.approaches[0].outward;
        const x = p.x - wall.x, z = p.z - wall.z;
        if (Math.abs(x * Math.cos(angle) + z * Math.sin(angle)) < 6 &&
            Math.abs(z * Math.cos(angle) - x * Math.sin(angle)) < 1.1) return true;
    }
    for (const h of lots) {
        if (inside(p, h, 0.8)) return true;
    }
    for (const pole of poles) {
        if ((p.x - pole.x) ** 2 + (p.z - pole.z) ** 2 < 0.8) return true;
    }
    for (const tree of trees) {
        if ((p.x - tree.x) ** 2 + (p.z - tree.z) ** 2 < (0.72 + tree.height * 0.016) ** 2) return true;
    }
    return false;
}

const poles = [...lamps, ...hydro];
