import { Group, Mesh, type BufferGeometry } from 'three';
import { weld } from '../car/parts.ts';
import { rail } from './dimensions.ts';
import type { Car } from '../drive/car.ts';
import { cabEnd } from './ends.ts';
import { brushedSteel, finishes } from './finish.ts';
import { interior } from './interior.ts';
import { shell } from './shell.ts';
import { undercarriage } from './undercarriage.ts';

// The R68 narrows above the belt line. Press the body, side glazing,
// fittings and ceilings together so the trim stays on the sheet metal.
// The central doorway stays plumb. Above the eaves just the roof narrows.
function taper(body: Group) {
    const inset = 0.121;
    const slope = inset / ((rail.halfBody - rail.jamb) * (rail.eave - rail.waist));
    for (const child of body.children) {
        if (!(child instanceof Mesh)) continue;
        const geometry = child.geometry as BufferGeometry;
        const points = geometry.getAttribute('position');
        const normals = geometry.getAttribute('normal');
        for (let i = 0; i < points.count; i++) {
            const x = points.getX(i), y = points.getY(i);
            if (Math.abs(x) <= rail.jamb || y <= rail.waist) continue;
            const reach = x - Math.sign(x) * rail.jamb;
            const pinch = slope * (Math.min(y, rail.eave) - rail.waist);
            points.setX(i, x - reach * pinch);
            // Inverse transpose of the shear and scale above.
            const nx = normals.getX(i) / (1 - pinch);
            normals.setX(i, nx);
            if (y < rail.eave) normals.setY(i, normals.getY(i) + nx * reach * slope);
        }
        geometry.normalizeNormals();
    }
}

// Our road-going 2924 has the full-width operating cab at both ends.
// The two faces differ only in which headlights and markers are active.
export function r68() {
    const chassis = new Group();
    chassis.name = 'R68 2924';
    chassis.scale.setScalar(rail.scale);
    const m = finishes();
    const body = new Group();
    body.name = 'Body';
    shell(body, m);
    cabEnd(body, m, true);
    cabEnd(body, m, false);
    interior(body, m);
    const trucks = undercarriage(chassis, body, m);
    chassis.add(weld(body));
    taper(body);
    brushedSteel(body, m);

    function update(car: Car, headlights: boolean, dt: number, preview: boolean) {
        const damp = preview ? 1 : 1 - Math.exp(-4 * dt);
        body.rotation.x += (car.acceleration * 0.0013 - body.rotation.x) * damp;
        body.rotation.z += (car.yawRate * car.speed * 0.0041 - body.rotation.z) * damp;
        trucks(car.steer, car.travel);
        m.beam.emissiveIntensity = headlights ? 9.4 : 0;
        m.red.emissiveIntensity = car.brakes ? 18 : 6;
        return headlights;
    }
    return { chassis, suspension: body.quaternion, update, materials: m, reflective: [m.steel, m.alloy, m.roof, m.chrome, m.glass, m.sill] };
}
