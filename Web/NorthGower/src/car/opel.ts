import { Group, Mesh, PlaneGeometry, ShaderMaterial } from 'three';
import type { Car } from '../drive/car.ts';
import { shell } from './body.ts';
import { cabin } from './cabin.ts';
import { frontDetails } from './front.ts';
import { finishes, stripeBody, weld } from './parts.ts';
import { rearDetails } from './rear.ts';
import { mountWheels } from './wheels.ts';

function contactShadow() {
    const shade = new Mesh(new PlaneGeometry(3.2, 5.8), new ShaderMaterial({
        transparent: true, depthWrite: false,
        vertexShader: `
            varying vec2 p;
            void main() {
                p = position.xy;
                gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0);
            }`,
        fragmentShader: `
            varying vec2 p;
            void main() {
                vec2 d = abs(p);
                float gap = length(max(d - vec2(0.52, 1.56), vec2(0.0)));
                float under = 0.86 * (1.0 - smoothstep(0.0, 0.77, gap));
                vec2 contact = (d - vec2(0.65, 1.215)) * vec2(4.7, 3.5);
                float tyre = 1.0 - smoothstep(0.35, 1.65, length(contact));
                gl_FragColor = vec4(0.008, 0.006, 0.005, max(tyre, under));
            }`,
    }));
    shade.rotation.x = -Math.PI / 2;
    shade.position.y = 0.009;
    return shade;
}

export function opel() {
    const chassis = new Group();
    const body = new Group();
    chassis.name = '1971 Opel GT';
    body.name = 'Body';
    const m = finishes();
    shell(body, m);
    cabin(body, m);
    rearDetails(body, m);
    const lamps = frontDetails(body, m);
    weld(body);
    stripeBody(body, m.paint);
    for (const lamp of lamps) {
        lamp.pivot.name = lamp.side < 0 ? 'Left headlight' : 'Right headlight';
        body.add(lamp.pivot);
    }
    chassis.add(body, contactShadow());
    const wheels = mountWheels(chassis, m);
    let angle = 0;
    function update(car: Car, headlights: boolean, dt: number) {
        chassis.position.set(car.x, 0, car.z);
        chassis.rotation.y = -car.heading;
        const damp = 1 - Math.exp(-7 * dt);
        body.rotation.x += (car.acceleration * 0.0024 - body.rotation.x) * damp;
        body.rotation.z += (car.yawRate * car.speed * 0.0032 - body.rotation.z) * damp;
        wheels(car.steer, car.travel);
        m.red.emissiveIntensity = car.brakes ? 14 : headlights ? 4 : 0.8;
        m.beam.emissiveIntensity = headlights ? 2 : 0;
        angle = Math.max(0, Math.min(1, angle + (headlights ? 1 : -1) * dt * 2.5));
        for (const { pivot, side } of lamps) {
            pivot.visible = angle > 0;
            pivot.rotation.z = side * Math.PI * (1 - angle);
        }
    }
    return { chassis, update };
}
