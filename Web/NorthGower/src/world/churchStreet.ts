import { Color, type Texture } from 'three';
import { charcoal, trim, type Exterior } from './exterior.ts';
import { bayPlan, screenedPlan, verandaPlan } from './floorPlans.ts';
import type { Batch } from './tiles.ts';

const milk = new Color(0xf0f0e8), cedar = new Color(0x864a44), screen = new Color(0x3c4345);
const leaf = new Color(0x77957a), sill = new Color(0xd5d5cc), pewter = new Color(0xb4bcbe);
const slate = new Color(0x535e6d), right = Math.PI / 2;

// Three dark screen sections continue around both short returns of
// the porch. The upper windows belong to the taller gable behind it.
function screened(b: Exterior, batch: Batch, sheet: Texture) {
    const { main, rear, porch } = screenedPlan;
    const { box, walls, pitched, sash, steps, canopy } = b;
    for (const wing of [main, rear]) {
        const wall = { ...wing, eave: wing.roofline.eave, tint: milk };
        walls(wall);
        pitched({ ...wall, peak: wing.height, roof: pewter, ridgeOffset: 0.23, cover: batch.surface(sheet) });
    }
    for (const x of [-1.78, 0.51]) sash(x, 4.44, 6.99, 0.77, 1.66, 0);
    for (const s of [-1, 1]) {
        const x = s < 0 ? -3.43 : 2.53;
        for (const z of [0.04, 5.39]) {
            for (const y of [1.14, 3.76]) sash(x, y, z, 0.84, 1.29, s * right);
        }
        sash(s < 0 ? -3.43 : 1.34, 1.14, -5.91, 1.31, 1.13, s * right);
    }

    const wall = { ...porch, eave: 2.94, tint: milk };
    walls(wall);
    canopy(porch.x, 2.97, 6.98, 5.94, 2.61, 1.04, pewter);
    box(porch.x, 0.42, 9.38, 5.55, 0.14, 0.22, sill);
    for (let i = 0; i < 3; i++) {
        const x = porch.x + (i - 1) * 1.79;
        box(x, 1.08, 9.38, 1.7, 1.64, 0.1, screen);
        box(x, 1.04, 9.44, 1.71, 0.065, 0.16, trim);
    }
    for (const x of [-3.45, 2.09]) box(x, 1.08, porch.z, 0.11, 1.64, 2.04, screen);
    steps(-0.31, 0.32, 9.34, 1.41);
}

function veranda(b: Exterior, batch: Batch, sheet: Texture) {
    const { main, porch, rear } = verandaPlan;
    const { walls, pitched, box, sash, entrance, steps, canopy, railing } = b;
    for (const wing of [main, rear]) {
        const wall = { ...wing, tint: cedar, eave: wing === main ? 4.84 : 3.11 };
        walls(wall);
        pitched({ ...wall, peak: wing.height, across: true, roof: pewter, cover: batch.surface(sheet),
            ridgeOffset: wing === main ? -0.46 : 0 });
    }
    for (const x of [-3.51, -2.2, 1.98, 3.39]) sash(x, 1.06, 5.15, 0.95, 1.57);
    for (const s of [-1, 1]) {
        for (const z of [-0.57, 2.81]) {
            for (const y of [1.06, 4.23]) sash(5.21 * s, y, z, 0.85, 1.43, s * right);
        }
    }
    entrance(-0.26, 0.51, 5.15, trim);
    const end = porch.z + porch.depth / 2;
    box(porch.x, -0.8, porch.z, porch.width, 1.3, porch.depth, charcoal);
    box(porch.x, 0.39, porch.z, porch.width + 0.14, 0.13, porch.depth + 0.18, sill);
    canopy(porch.x, 3.1, 5.11, 10.14, 2.68, 0.88, pewter);
    const pediment = { x: -0.26, z: porch.z, width: 3.05, depth: 2.48, eave: 3.08, tint: cedar };
    pitched({ ...pediment, peak: 4.65, roof: pewter, cover: batch.surface(sheet), joinedRear: true });
    const posts = [-5.1, -3.11, -1.08, 0.56, 2.57, 4.53];
    for (const [i, x] of posts.entries()) {
        box(x, 0.44, end, 0.15, 2.69, 0.15, trim);
        box(x, 2.77, end, 0.241, 0.26, 0.24, sill);
        if (i && i !== 3) railing((posts[i - 1] + x) / 2, 0.51, end, x - posts[i - 1], trim);
    }
    for (const x of [-5.1, 4.53]) railing(x, 0.5, porch.z, porch.depth, trim, right);
    steps(-0.26, 0.49, end, 1.58);
}

function bayHouse(b: Exterior, batch: Batch, sheet: Texture) {
    const { main, rear, bay, porch } = bayPlan;
    const { walls, pitched, sash, box, entrance, canopy, steps, solid, v } = b;
    const house = { ...main, tint: milk, eave: 5.49 };
    walls(house);
    pitched({ ...house, peak: main.height, roof: slate, across: true, ridgeOffset: -0.61 });
    const wing = { ...rear, tint: milk, eave: rear.roofline.eave };
    walls(wing);
    pitched({ ...wing, peak: rear.height, cover: batch.surface(sheet), roof: leaf });
    for (const s of [-1, 1]) {
        const x = s < 0 ? -5.21 : 4.21;
        for (const z of [0.29, 3.68]) for (const y of [0.93, 4.31]) {
            sash(x, y, z, 0.947, 1.66, s * right, charcoal);
            box(x, y + 1.67, z, 0.29, 0.11, 1.16, charcoal);
        }
        sash(s < 0 ? -5.21 : 2.32, 1.14, -5.41, 1.28, 1.07, s * right, charcoal);
    }

    // The angled cheeks and short skirt between storeys catch light
    // from both directions as the car passes the projecting bay.
    const gable = { ...bay, depth: 5.91, z: 4.715, tint: milk, eave: bay.roofline.eave };
    walls({ ...bay, tint: milk, eave: gable.eave });
    pitched({ ...gable, peak: bay.height, roof: slate, joinedRear: true });
    const centre = -2.975;
    for (const y of [0.54, 3.39]) {
        box(centre, y - 0.21, 7.96, 2.52, 2.67, 0.75, sill);
        for (const side of [-1, 1]) {
            sash(centre + side * 0.58, y + 0.293, 8.35, 1.01, 1.8, 0, charcoal);
            const x = centre + side * 1.58;
            const { box } = b.frame(x, 8, side * 0.79);
            box(0, y - 0.21, 0, 0.978, 2.67, 0.18, sill);
            sash(x, y + 0.293, 8, 0.72, 1.8, side * 0.79, charcoal);
            const base = y + 2.39;
            solid.quad(v(centre, base, 8.51), v(x, base, 8.51), v(x + side * 0.51, base + 0.35, 7.62),
                v(centre, base + 0.35, 7.62), slate);
        }
    }
    sash(1.04, 3.76, 5.86, 1.16, 1.39, 0, charcoal);
    sash(2.83, 1.03, 5.86, 1.28, 1.54, 0, charcoal);
    entrance(0.38, 0.43, 5.86, greenDoor);
    box(porch.x, -0.53, porch.z, porch.width, 0.96, porch.depth, sill);
    canopy(porch.x, 2.96, 5.83, 5.11, 2.03, 0.64, slate);
    for (const x of [-0.52, 1.36, 4.09]) box(x, 0.42, 7.5, 0.17, 2.6, 0.17, trim);
    steps(0.38, 0.43, 7.55, 1.46);
}

function serviceGarage(b: Exterior, batch: Batch, sheet: Texture) {
    const store = { x: 0, z: 0, width: 8.4, depth: 18.2, tint: milk, eave: 2.5 };
    b.walls(store);
    b.pitched({ ...store, across: true, peak: 6.69, ridgeOffset: 6.16, cover: batch.surface(sheet), roof: pewter });
    for (const x of [-1.97, 1.97]) {
        b.box(x, -0.2, 9.16, 3.5, 2.62, 0.11, sill);
        for (let i = 0; i < 8; i++) b.box(x, i * 0.29, 9.23, 3.43, 0.03, 0.04, screen);
    }
}

function redGarage(b: Exterior, batch: Batch, sheet: Texture) {
    const shed = { x: 0, z: 0, width: 10.9, depth: 8.8, tint: milk, eave: 2.33 };
    b.walls(shed);
    b.pitched({ ...shed, across: true, peak: 3.47, cover: batch.surface(sheet), roof: cedar });
    b.box(2.04, -0.11, 4.48, 5.49, 2.34, 0.17, sill);
    for (let i = 0; i < 6; i++) b.box(-0.14 + i * 0.87, 1.44, 4.58, 0.72, 0.29, 0.035, screen);
    b.entrance(-2.64, 0.01, 4.42, charcoal);
}

const greenDoor = new Color(0x314b3b);
export const churchStreet = { redGarage, serviceGarage, screened, veranda, bay: bayHouse };
