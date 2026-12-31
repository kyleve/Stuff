import {
    BufferAttribute, BufferGeometry, DataTexture, DoubleSide, DynamicDrawUsage, LinearFilter,
    LinearMipmapLinearFilter, Mesh, MeshBasicMaterial, RepeatWrapping,
} from 'three';
import { vehicles, type Vehicle } from '../car/vehicles.ts';
import { axlePose, inWorld } from '../drive/articulation.ts';
import type { Car } from '../drive/car.ts';
import type { Elevation } from './elevation.ts';
import { viewLayer } from './layers.ts';
import { distance, mix, offset, type Pose } from './roads.ts';

function tread() {
    const size = 64;
    const data = new Uint8Array(size * size * 4);
    for (let row = 0; row < size; row++) {
        for (let col = 0; col < size; col++) {
            const x = Math.abs(col - 31.5);
            const voids = Math.abs(x - 11) < 2 || Math.abs(x - 21) < 1.5 || (row + x * 0.75) % 16 < 4;
            const i = (row * size + col) * 4;
            data[i] = data[i + 1] = data[i + 2] = 255;
            data[i + 3] = (voids ? 106 : 245) * Math.min(1, (32 - x) / 6);
        }
    }
    const map = new DataTexture(data, size, size);
    map.wrapT = RepeatWrapping;
    map.magFilter = LinearFilter;
    map.minFilter = LinearMipmapLinearFilter;
    map.generateMipmaps = map.needsUpdate = true;
    return map;
}

// Each slot holds two independent ribbons. Wrapping the buffer can
// overwrite the oldest pair without connecting it to the newest one.
export function tyreTracks(elevation: Elevation) {
    const capacity = 512;
    const position = new BufferAttribute(new Float32Array(capacity * 8 * 3), 3).setUsage(DynamicDrawUsage);
    const uv = new BufferAttribute(new Float32Array(capacity * 8 * 2), 2).setUsage(DynamicDrawUsage);
    const geometry = new BufferGeometry();
    geometry.setAttribute('position', position);
    geometry.setAttribute('uv', uv);
    const faces = [];
    for (let i = 0; i < capacity * 8; i += 4) faces.push(i, i + 1, i + 2, i + 1, i + 3, i + 2);
    geometry.setIndex(faces);
    geometry.setDrawRange(0, 0);
    const mesh = new Mesh(geometry, new MeshBasicMaterial({
        map: tread(), color: 0x050e1a, opacity: 0.49, transparent: true, depthWrite: false, side: DoubleSide,
        polygonOffset: true, polygonOffsetFactor: -1, polygonOffsetUnits: -1,
    }));
    mesh.material.forceSinglePass = true;
    mesh.layers.set(viewLayer);
    mesh.frustumCulled = false;
    mesh.visible = false;
    let index = 0;
    let last: Pose | undefined;
    let driver: Car | undefined;
    let metres = 0;
    function print(p: Pose, start: number, vehicle: Vehicle) {
        const { rear } = vehicles[vehicle];
        for (let i = 0; i < 4; i++) {
            const side = i < 2 ? -1 : 1;
            const outer = i % 2;
            const q = offset(p, p.heading, side * rear.track / 2 + (2 * outer - 1) * rear.halfWidth);
            const vertex = start + (i < 2 ? 0 : 4) + outer;
            position.setXYZ(vertex, q.x, elevation(q) + 0.012, q.z);
            uv.setXY(vertex, outer, metres / 0.37);
        }
    }

    function follow(car: Car, winter: boolean) {
        if (!winter && !last) return;
        if (driver !== car || !winter) {
            driver = car;
            index = metres = 0;
            geometry.setDrawRange(0, 0);
            last = undefined;
            mesh.visible = false;
        }
        if (!winter) return;
        const axle = inWorld(car, axlePose(car.rig.rear.cab, vehicles[car.vehicle].rear));
        last ??= axle;
        const length = distance(last, axle);
        if (length < 0.28) return;
        const count = Math.ceil(length / 0.51);
        const from = last;
        for (let i = 1; i <= count; i++) {
            print(last, index * 8, car.vehicle);
            metres += length / count;
            last = { ...mix(from, axle, i / count), heading: from.heading + (axle.heading - from.heading) * i / count };
            print(last, index * 8 + 2, car.vehicle);
            geometry.drawRange.count = Math.max(geometry.drawRange.count, (index + 1) * 12);
            index = (index + 1) % capacity;
        }
        position.needsUpdate = uv.needsUpdate = true;
        mesh.visible = true;
    }
    return { mesh, follow };
}
