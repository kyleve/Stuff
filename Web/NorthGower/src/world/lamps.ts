import {
    AdditiveBlending, Group, Mesh, MeshBasicMaterial, PointLight, SphereGeometry, SpotLight,
    Sprite, SpriteMaterial, Vector3, type Camera, type Matrix4,
} from 'three';
import { rearLighting, vehicles } from '../car/vehicles.ts';
import type { Car } from '../drive/car.ts';
import type { Conditions } from '../drive/conditions.ts';
import type { Fixture } from './streetLights.ts';
import { canvas, canvasMap } from './textures.ts';
import { viewLayer } from './layers.ts';

function makeFlare() {
    const ctx = canvas(128, 128);
    const glow = ctx.createRadialGradient(64, 64, 0, 64, 64, 64);
    for (const [stop, alpha] of [[0, 1], [0.04, 0.69], [0.09, 0.29], [0.17, 0.136], [0.32, 0.046], [0.63, 0.011], [1, 0]]) {
        glow.addColorStop(stop, 'rgba(255,255,255,' + alpha + ')');
    }
    ctx.fillStyle = glow;
    ctx.fillRect(0, 0, 128, 128);
    const map = canvasMap(ctx);
    return (color: number, size: number) => {
        const sprite = new Sprite(new SpriteMaterial({ map, color, blending: AdditiveBlending, depthWrite: false }));
        sprite.scale.set(size, size, 1);
        return sprite;
    };
}

export function lamps(camera: Camera, streets: Set<Fixture>, homes: Set<Fixture>) {
    const group = new Group();
    const flare = makeFlare();
    const plate = new PointLight(0xffe5c6, 0.035, 0.64, 1.9);
    plate.position.set(0, 0.73, 2.25);
    const leading = new Group(), trailing = new Group();
    leading.matrixAutoUpdate = trailing.matrixAutoUpdate = false;
    trailing.add(plate);
    group.add(leading, trailing);
    const beams = [-1, 1].map(side => {
        const head = new SpotLight(0xffe5bf, 0, 71, 0.338, 0.886, 1.05);
        const tail = new PointLight(0xff260c, 0, 2.3, 1.86);
        const front = flare(0xffe3b3, 1.09);
        const rear = flare(0xff1f11, 0.87);
        front.layers.set(viewLayer);
        rear.layers.set(viewLayer);
        leading.add(head, head.target, front);
        trailing.add(tail, rear);
        return { side, head, tail, front, rear };
    });

    // Only nearby lights need to illuminate geometry. A larger ring of
    // visible bulbs and halos keeps the next few blocks lit in the distance.
    const spill = Array.from({ length: 6 }, () => new PointLight(0xffc174, 0, 27, 2));
    group.add(...spill);
    const geometry = new SphereGeometry(0.13, 10, 6);
    const material = new MeshBasicMaterial({ color: 0xffdc97 });
    const bulbs = Array.from({ length: 36 }, () => {
        const bulb = new Mesh(geometry, material);
        const glow = flare(0xffbd68, 1);
        group.add(bulb, glow);
        return { bulb, glow };
    });
    const nearby: Fixture[] = [];
    const eye = new Vector3(), rearEye = new Vector3();

    function update(car: Car, { lamps, headlights, wetness, season }: Conditions, ready: boolean, frontBody: Matrix4, rearBody: Matrix4) {
        // Three specializes every lit shader for the number of light
        // sources. Keep the pool attached and dim unused lamps to zero
        // so the first sunset or press of H never recompiles the village.
        // The probe temporarily hides the chassis. Keep its pools of light
        // on the street while it captures the view reflected in the paint.
        leading.matrix.copy(frontBody);
        trailing.matrix.copy(rearBody);
        leading.matrixWorldNeedsUpdate = trailing.matrixWorldNeedsUpdate = true;
        leading.worldToLocal(eye.copy(camera.position));
        trailing.worldToLocal(rearEye.copy(camera.position));
        const { head: beam, tail: marker } = vehicles[car.vehicle];
        const { constant, plate: hasPlate, spill: reflection } = rearLighting[car.vehicle];
        const tailLights = headlights || constant;
        plate.intensity = headlights && hasPlate ? 0.035 : 0;
        for (const { side, head, tail, front, rear } of beams) {
            // A centred fitting uses just one of the two light sources.
            const lit = ready && (beam.x !== 0 || side > 0);
            const markerPresent = marker.x !== 0 || side > 0;
            // A small bias along the sight line clears the lens without
            // creating a second bright spot at oblique viewing angles.
            front.position.set(beam.x * side, beam.y, beam.z).lerp(eye, 0.009);
            rear.position.set(marker.x * side, marker.y, marker.z).lerp(rearEye, 0.009);
            head.position.set(beam.x * side, beam.y, beam.z - 0.24);
            head.target.position.set(beam.x === 0 ? 0 : 1.47 * side + 0.47, 0.205, beam.z - 19);
            tail.position.set(marker.x * side, marker.y - reflection.down, marker.z + reflection.back);
            head.intensity = lit ? (season === 'winter' ? 66 : 147) : 0;
            tail.intensity = markerPresent ? (car.brakes ? 0.46 : tailLights ? 0.152 : 0) * reflection.power : 0;
            front.visible = lit && eye.z < beam.z - 0.22;
            rear.visible = markerPresent && (car.brakes || tailLights) && rearEye.z > marker.z + 0.06;
            front.material.opacity = 0.44;
            rear.material.opacity = car.brakes ? 0.32 : 0.163;
        }
        const distance = ({ position: p }: Fixture) => (p.x - car.x) ** 2 + (p.z - car.z) ** 2;
        nearby.length = 0;
        if (lamps > 0) {
            for (const site of streets) if (distance(site) < 160 ** 2) nearby.push(site);
            for (const site of homes) if (distance(site) < 102 ** 2) nearby.push(site);
            nearby.sort((a, b) => distance(a) - distance(b));
        }
        material.color.setHex(0xffdc97).multiplyScalar(9 * lamps);
        bulbs.forEach(({ bulb, glow }, i) => {
            const site = nearby[i];
            bulb.visible = glow.visible = !!site;
            if (!site) return;
            const { position, porch } = site;
            bulb.position.copy(position);
            bulb.scale.y = porch ? 1.23 : 0.53;
            glow.position.copy(position).lerp(camera.position, 0.009);
            glow.scale.setScalar(porch ? 3.03 : 7.33 + wetness * 3.37);
            glow.material.opacity = lamps * (porch ? 0.96 : 1.49);
        });
        spill.forEach((light, i) => {
            const site = nearby[i];
            light.intensity = 0;
            if (!site) return;
            light.position.copy(site.spill);
            light.color.setHex(site.porch ? 0xffb468 : 0xffc689);
            light.distance = site.porch ? 6.22 : 27;
            light.intensity = (site.porch ? 4.62 : 111) * lamps;
        });
    }
    return { group, update };
}
