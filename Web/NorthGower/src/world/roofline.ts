import { Color } from 'three';
import type { Building } from './buildings.ts';
import type { Elevation } from './elevation.ts';
import { taylorPlan, type Wing } from './floorPlans.ts';
import { isFarm } from './farmSites.ts';
import { buildingFrame, type Faces } from './geometry.ts';
import { defaultEave, profile, roofPanels, type Pitch } from './roofs.ts';
import { fieldHouse, porch, shelter, storeRoof } from './parkBuildings.ts';
import { hallRoof } from './recreationCentre.ts';
import { randomAt } from './random.ts';

const slate = new Color(0x544f49), tin = new Color(0xa3a19c);
const stone = new Color(0xaaa197);

function closedRoof(plan: Pitch, along: ReturnType<typeof buildingFrame>['v'], faces: Faces, wall: Color) {
    const { half, end, shift } = roofPanels(plan, along, faces);
    if (plan.hip) return;
    for (const side of [-1, 1]) {
        const z = end * side, x = half * side;
        const tip = along(shift, plan.peak, z);
        faces.quad(along(-x, plan.eave, z), along(x, plan.eave, z), tip, tip, wall);
    }
}

// At several hundred metres only the outline and the contrast between
// roofs and walls read clearly. Keep the same wings as the close view.
export function roofline(h: Building, elevation: Elevation, faces: Faces) {
    const ground = elevation(h.pad);
    const sunlit = new Color(0xcfcac1).multiplyScalar(0.49 + randomAt(h)() * 0.39);
    if (h.landmark === 'picnicShelter') return shelter(buildingFrame(h, ground, faces), faces, faces);
    if (h.landmark === 'ballPorch') return porch(buildingFrame(h, ground, faces));
    if (h.landmark === 'ballStore' || h.landmark === 'ballHouse') {
        const { v, box } = buildingFrame(h, ground, faces);
        const plan = h.landmark === 'ballHouse' ? fieldHouse : storeRoof;
        box(0, -2, 0, h.width, plan.eave + 2, h.depth, plan.tint);
        const ridge = (x: number, y: number, z: number) => plan.across ? v(z, y, -x) : v(x + plan.x, y, z);
        closedRoof(plan, ridge, faces, plan.tint);
        return;
    }
    if (h.landmark === 'taylorHall') {
        const { v, box } = buildingFrame(h, ground, faces);
        hallRoof(v, faces, faces);
        for (const wing of Object.values(taylorPlan)) {
            box(wing.x, -2, wing.z, wing.width, 2 + Math.min(taylorPlan.main.eave, wing.height), wing.depth, sunlit);
        }
        return;
    }
    const farm = h.landmark && isFarm(h.landmark);
    for (const part of h.parts ?? [h]) {
        const y = farm ? elevation(part) : ground;
        const { v, box } = buildingFrame(part, y, faces);
        const { height, depth, width } = part;
        if ('radius' in part && part.radius !== undefined) {
            const r = part.radius;
            faces.beam(v(0, -1, 0), v(0, height - r * 0.61, 0), r, r, stone, 12);
            faces.beam(v(0, height - r * 0.61, 0), v(0, height, 0), r, 0.48, tin, 12);
            continue;
        }
        const { roofline }: Wing = part;
        if (roofline?.type === 'spire') {
            const { eave } = roofline;
            const radius = Math.min(width, depth) / 2;
            box(0, -2, 0, width, eave - 1.25, depth, stone);
            faces.beam(v(0, eave - 3.3, 0), v(0, eave, 0), radius, radius * 0.91, sunlit, 8);
            faces.beam(v(0, eave, 0), v(0, height, 0), radius * 0.83, 0.05, tin, 8);
            continue;
        }
        if (roofline?.type === 'flat' || h.landmark === 'school') {
            box(0, -2, 0, width, height + 2, depth, sunlit);
            continue;
        }
        if (roofline?.type === 'profile') {
            // Preserve the silhouette of the arch or gambrel when switching
            // from the detailed sheets to one face per change of slope.
            const end = depth / 2;
            for (let i = 1; i < roofline.points.length; i++) {
                const [x, y] = roofline.points[i - 1], [u, top] = roofline.points[i];
                faces.quad(v(x, y, -end), v(x, y, end), v(u, top, end), v(u, top, -end), tin);
                for (const z of [-end, end]) {
                    faces.quad(v(x, -2, z), v(u, -2, z), v(u, top, z), v(x, y, z), sunlit);
                }
            }
            for (const [x, y] of [roofline.points[0], roofline.points.at(-1)!]) {
                faces.quad(v(x, -2, -end), v(x, -2, end), v(x, y, end), v(x, y, -end), sunlit);
            }
            continue;
        }
        const roof = h.ridge?.tint ? new Color(h.ridge.tint) : slate;
        const pitch = h.landmark ? {
            across: roofline?.type !== 'gable', eave: roofline?.eave ?? defaultEave(height),
            hip: 0, ridgeOffset: 0,
        } : profile(h);
        const { eave, across } = pitch;
        box(0, -2, 0, width, eave + 2, depth, sunlit);
        const along = (x: number, y: number, z: number) => across ? v(z, y, -x) : v(x, y, z);
        const plan = { ...pitch, width, depth, peak: height, roof, overhang: 0.43 };
        closedRoof(plan, along, faces, sunlit);
    }
}
