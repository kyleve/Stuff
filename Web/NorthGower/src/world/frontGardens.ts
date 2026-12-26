import { driveEntrances } from './buildings.ts';
import { bearing, distance, mix, offset } from './roads.ts';

// The surveying axes run along the drive from the road to the garage,
// then to the right. Keep the paving, garden beds and collisions in the
// same frame when a garage moves or a bend in the street is corrected.
export const gardens = driveEntrances.flatMap(({ drive }) => {
    const { garden, kerb, front, width } = drive;
    if (!garden) return [];
    const heading = bearing(kerb, front);
    const at = (along: number, right: number) => offset(kerb, heading, right, along);
    const beds = garden.beds?.map(([s, d, length, radius]) => ({
        ...at(s, d), heading, length, radius,
    })) ?? [];
    const shrubs = garden.shrubs?.map(([s, d, height]) => ({ ...at(s, d), height })) ?? [];
    const walls = garden.walls?.map(([s, d, end, side, breadth]) => {
        const a = at(s, d), b = at(end, side);
        return {
            ...mix(a, b, 0.5), width: breadth, depth: distance(a, b), height: 0.65,
            yaw: -bearing(a, b), a, b,
        };
    }) ?? [];
    return [{ ...kerb, heading, width, length: distance(kerb, front), band: garden.band, beds, shrubs, walls }];
});
