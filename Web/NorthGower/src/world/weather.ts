import {
    InstancedBufferAttribute, InstancedBufferGeometry, Matrix4, Mesh, PlaneGeometry, ShaderMaterial, Vector2, Vector3,
    type Group, type Texture,
} from 'three';
import { rearLighting, vehicles } from '../car/vehicles.ts';
import type { Car } from '../drive/car.ts';
import type { Conditions } from '../drive/conditions.ts';
import { viewLayer } from './layers.ts';
import { randomAt } from './random.ts';
import sprayShader from './spray.glsl?raw';
import vertexShader from './precipitation.glsl?raw';

export function weather(chassis: Group, patches: Texture) {
    // One quad per drop. Seed a repeating volume in world coordinates
    // and wrap around the camera so driving through it produces parallax.
    const quad = new PlaneGeometry();
    const geometry = new InstancedBufferGeometry();
    geometry.setIndex(quad.index);
    geometry.setAttribute('position', quad.getAttribute('position'));
    const random = randomAt({ x: 0, z: 0 });
    const seeds = Float32Array.from({ length: 6800 * 4 }, () => random());
    geometry.setAttribute('seed', new InstancedBufferAttribute(seeds, 4));
    const air = {
        worldToCar: { value: new Matrix4() }, seconds: { value: 0 }, beams: { value: false },
        roadOrigin: { value: chassis.position }, headlamp: { value: new Vector3() }, mist: { value: 0 }, hazeMap: { value: patches },
    };
    const speed = { value: 0 };
    const fragmentShader = `
        varying vec2 drop;
        varying vec4 tint;
        void main() {
            float a = 1.0 - smoothstep(0.04, 0.25, dot(drop, drop));
            gl_FragColor = vec4(tint.rgb, tint.a * a);
            #include <colorspace_fragment>
        }`;
    const wetness = { value: 0 }, tailLights = { value: false };
    const snowfall = { value: false };
    const uniforms = {
        ...air, speed, wetness, snowfall, tailLights, frontWheel: { value: new Vector2() },
        rearWheel: { value: new Vector2() },
    };
    function particles(buffer: InstancedBufferGeometry, vertex: string) {
        const material = new ShaderMaterial({
            uniforms, transparent: true, depthWrite: false, fragmentShader, vertexShader: vertex,
        });
        const mesh = new Mesh(buffer, material);
        mesh.frustumCulled = false;
        mesh.layers.set(viewLayer);
        mesh.renderOrder = 6;
        return mesh;
    }
    const veil = particles(geometry, vertexShader);
    const plume = new InstancedBufferGeometry();
    plume.setIndex(quad.index);
    plume.setAttribute('position', quad.getAttribute('position'));
    plume.setAttribute('seed', geometry.getAttribute('seed'));
    plume.instanceCount = 560;
    const spray = particles(plume, sprayShader);
    chassis.add(spray);

    function update(conditions: Conditions, seconds: number, car: Car, ready: boolean, body: Matrix4) {
        const { head, front, rear } = vehicles[car.vehicle];
        uniforms.frontWheel.value.set(front.track / 2, front.z);
        uniforms.rearWheel.value.set(rear.track / 2, rear.z);
        air.headlamp.value.set(head.x, head.y, head.z);
        wetness.value = conditions.wetness;
        tailLights.value = conditions.headlights || rearLighting[car.vehicle].constant;
        const { truck } = car.speed > 0 ? car.rig.rear : car.rig.front;
        spray.position.set(truck.x, 0, truck.z);
        spray.rotation.y = -truck.heading;
        spray.visible = wetness.value > 0 && Math.abs(car.speed) > 3 && !car.offRoad;
        snowfall.value = conditions.precipitation === 'snow';
        veil.visible = conditions.precipitation !== 'none';
        air.mist.value = conditions.mist;
        air.seconds.value = seconds;
        air.beams.value = ready;
        speed.value = car.speed;
        air.worldToCar.value.copy(body).invert();
        return veil.visible ? 1 / 30 : Infinity;
    }
    return { veil, air, update };
}

export type Air = ReturnType<typeof weather>['air'];
