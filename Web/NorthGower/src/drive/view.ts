import { PerspectiveCamera } from 'three';
import type { Elevation } from '../world/elevation.ts';
import { crossing } from '../world/traffic.ts';
import { clamp, distance, offset, type Pose } from '../world/roads.ts';
import type { Car, wheelPlane } from './car.ts';

const cameras = ['Chase', 'Hood', 'Overhead'] as const;

export function drivingView(elevation: Elevation) {
    const camera = new PerspectiveCamera(43, 1, 0.085, 500);
    let mode: typeof cameras[number] = 'Chase';
    const initial = { orbit: 0.7, height: 1.77 };
    let { orbit, height } = initial;
    let zoom = 1;
    let follow = 0;
    let dragging = false;
    let introduced = false;

    function reset(pose: Pose) {
        ({ orbit, height } = distance(pose, crossing) < 50 ? { orbit: 0, height: 2.65 } : initial);
        zoom = 1;
        introduced = dragging = false;
    }

    function cycle() {
        mode = cameras[(cameras.indexOf(mode) + 1) % cameras.length];
        orbit = 0;
        zoom = 1;
        height = 2.53;
        dragging = false;
        return mode;
    }

    function update(car: Car, dt: number, backwards: boolean, plane: ReturnType<typeof wheelPlane>) {
        const speed = Math.abs(car.speed);
        const moving = speed > 0.2;
        if (!introduced) follow = car.heading;
        if (moving) introduced = true;
        const spring = 1 - Math.exp(-6.6 * dt);
        const delta = car.heading - follow;
        follow += Math.atan2(Math.sin(delta), Math.cos(delta)) * (1 - Math.exp(-14 * dt));
        if (moving && !dragging) {
            orbit -= Math.atan2(Math.sin(orbit), Math.cos(orbit)) * spring;
            height += (2.77 - height) * spring;
            zoom += (1 - zoom) * spring;
        }
        const portrait = clamp(1.32 / camera.aspect, 1, 2.7);
        const look = backwards ? Math.PI : 0;
        if (mode === 'Hood') {
            const eye = offset(car, car.heading, -0.25, 0.37);
            const goal = offset(car, car.heading + look, -0.25, 24);
            camera.position.set(eye.x, plane.y + (backwards ? 1.35 : 1.072), eye.z);
            const grade = (elevation(goal) - plane.y) * 0.54 + (backwards ? -1 : 1) * plane.pitch * 11;
            camera.lookAt(goal.x, plane.y + grade - 1.37, goal.z);
            camera.rotateZ(plane.roll * (backwards ? -0.55 : 0.55));
            camera.fov = 63 + Math.min(12, speed * 0.28);
        } else {
            const high = mode === 'Overhead';
            const swing = high ? 0 : orbit;
            const radius = (high ? 8.2 : 6.16 * zoom + speed * 0.019) * (1 + (portrait - 1) * 0.318);
            const eye = offset(car, follow + swing + look, 0, -radius);
            const target = offset(car, car.heading + look, 0, high ? 3.2 : 0.85 * clamp(speed / 4, 0, 1));
            const y = high ? 9.8 : height + (portrait - 1) * 0.55;
            const road = elevation(eye);
            const rise = high ? 0 : clamp(road - plane.y, -0.48, 0.48) * 0.58;
            camera.position.set(eye.x, Math.max(plane.y + y + rise, road + 0.44), eye.z);
            // Raise the horizon gradually on approach so the overhead
            // signals remain visible when waiting at a stop line.
            const signal = clamp((48 - distance(car, crossing)) / 28, 0, 1);
            const aim = high ? 0 : Math.min(1.18, 0.56 + y * 0.49) - (portrait - 1) * 0.095 + 0.43 * signal;
            camera.lookAt(target.x, plane.y + aim, target.z);
            camera.fov = (high ? 49 : 43) + Math.min(10, speed * 0.34) + (portrait - 1) * 7.6;
        }
        camera.updateProjectionMatrix();
    }

    return {
        camera, update, reset, cycle,
        drag(active: boolean) { dragging = active && mode === 'Chase'; },
        rotate(x: number, y: number) {
            if (!dragging) return;
            orbit += x * 0.007;
            height = clamp(height + y * 0.014, 0.5, 5.8);
        },
        zoomBy(amount: number) {
            if (mode === 'Chase') zoom = clamp(zoom + amount * 0.00078, 0.59, 1.84);
        },
    };
}
