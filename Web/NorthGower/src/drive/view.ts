import { Euler, PerspectiveCamera, Quaternion, Vector3 } from 'three';
import { vehicles, type Vehicle } from '../car/vehicles.ts';
import { mapMuni } from '../muni/dimensions.ts';
import type { Elevation } from '../world/elevation.ts';
import { creekStart } from '../world/locations.ts';
import { nearWalls } from '../world/neighbourhood.ts';
import { hallLot } from '../world/recreationSite.ts';
import { schoolLot } from '../world/schoolSite.ts';
import { crossing } from '../world/traffic.ts';
import { clamp, distance, offset, type Point } from '../world/roads.ts';
import { home } from '../world/starts.ts';
import type { Car, wheelPlane } from './car.ts';

const cameras = ['Chase', 'Driver', 'Overhead'] as const;
const rail = { kind: 'rail', homeOrbit: -0.64, parked: 3.92, driver: 'Cab', chase: 7.55, reset: 7.55, drag: 0.026, low: 0.81, high: 13 } as const;
const up = new Vector3(0, 1, 0);
const profiles = {
    opel: { kind: 'sportsCar', driver: 'Hood', chase: 2.77, reset: 2.53, drag: 0.014, low: 0.5, high: 5.8 },
    powell: { ...rail, homeOrbit: 2.39, parked: 2.69, chase: 4.65, reset: 4.65 },
    r68: rail, ...mapMuni(() => rail),
    gvb15g: { ...rail, homeOrbit: -0.43, parked: 2.87, chase: 8.4, reset: 8.4 },
} as const;
const levelBody = new Quaternion();

// Frame the landmark above the bonnet, with the taller hall clear of the location label.
const entrances = [
    { pose: schoolLot.pose, orbit: 0.18, height: 2.42 },
    { pose: hallLot.pose, orbit: -0.14, height: 1.92 },
];

// Test the whole sight line, including an orbit that ends beyond a
// garage. The clearance covers the edge of the lens and projecting trim.
function roomBehind(car: Point, angle: number, radius: number) {
    for (let d = 0.4; d < radius + 0.4; d += 0.4) {
        const p = offset(car, angle, 0, -Math.min(d, radius));
        if (nearWalls(p, 0.79)) return Math.max(0.2, d - 0.4);
    }
    return radius;
}

export function drivingView(elevation: Elevation) {
    const camera = new PerspectiveCamera(43, 1, 0.085, 1850);
    let profile: typeof profiles[Vehicle] = profiles.opel;
    let mode: typeof cameras[number] = 'Chase';
    const initial = { orbit: 0.7, height: 1.77 };
    let { orbit, height } = initial;
    let zoom = 1;
    let showcase = 0;
    let follow = 0;
    let clearance = Infinity;
    let dragging = false;
    let framedByPlayer = false;
    let curbOrbit: number | undefined;
    let introduced = false;

    function reset(pose: Car) {
        profile = profiles[pose.vehicle];
        // Cars start in the lane. A guided cab is on the adjacent centre rail.
        const atHome = distance(pose, home) < 2 && Math.cos(pose.heading - home.heading) > 0.99;
        if (profile.kind === 'rail') {
            showcase = mode === 'Chase' ? 1 : 0;
            // Check the arc between portrait and landscape once on arrival.
            // Where a wall cuts it short, start closer to the centreline
            // so the cab stays in frame without steering the user's orbit.
            const tight = [0, 0.29, 0.4, 0.52].some(swing =>
                roomBehind(pose, pose.heading + swing, 23) < 23 || roomBehind(pose, pose.heading + Math.PI + swing, 23) < 23);
            orbit = atHome ? profile.homeOrbit : tight ? -0.08 : 0.52;
            height = profile.parked;
            zoom = 1;
        } else {
            const entrance = entrances.find(site => distance(pose, site.pose) < 1);
            const besideCreek = distance(pose, creekStart.pose) < 1;
            showcase = mode === 'Chase' && atHome ? 1 : 0;
            ({ orbit, height } = showcase ? { orbit: 1.285, height: 1.29 }
                : besideCreek ? { orbit: 1.44, height: 5.48 }
                : entrance ?? (distance(pose, crossing) < 50 ? { orbit: 0, height: 2.65 } : initial));
            zoom = besideCreek ? 1.15 : 1;
        }
        clearance = Infinity;
        introduced = dragging = framedByPlayer = false;
        curbOrbit = undefined;
    }

    function cycle() {
        mode = cameras[(cameras.indexOf(mode) + 1) % cameras.length];
        orbit = 0;
        showcase = 0;
        zoom = 1;
        clearance = Infinity;
        height = profile.reset;
        dragging = framedByPlayer = false;
        return mode === 'Driver' ? profile.driver : mode;
    }

    // A view from the operator's side of the end window. Looking back
    // uses the other cab so the full passenger compartment stays behind us.
    const orientation = new Euler();
    function cab(car: Car, backwards: boolean, plane: ReturnType<typeof wheelPlane>, suspension: Quaternion) {
        const side = backwards ? -1 : 1;
        orientation.set(plane.pitch, -car.heading, plane.roll, 'YXZ');
        // The desk moves with the body. Even a small amount of dive
        // over the long wheelbase can push it through a fixed camera.
        camera.quaternion.setFromEuler(orientation).multiply(suspension);
        const eye = vehicles[car.vehicle].eye;
        const z = backwards && 'rearZ' in eye ? eye.rearZ : side * eye.z;
        const { cab } = backwards ? car.rig.rear : car.rig.front;
        camera.position.set(side * eye.x, eye.y, z).applyAxisAngle(up, -cab.heading);
        camera.position.x += cab.x;
        camera.position.z += cab.z;
        camera.position.applyQuaternion(camera.quaternion);
        camera.position.x += car.x;
        camera.position.y += plane.y;
        camera.position.z += car.z;
        camera.rotateY((backwards ? Math.PI : 0) - cab.heading);
        camera.rotateX(-0.154);
        camera.fov = 64 + Math.min(6, Math.abs(car.speed) * 0.28);
    }

    function startsAtFront() {
        return profile.kind === 'rail' && Math.abs(profile.homeOrbit) > Math.PI / 2;
    }

    // Portrait narrows the orbit to keep both cabs visible. A complete
    // turn is 2π in the displayed angle, before converting back to orbit.
    function orbitScale() {
        return profile.kind === 'rail' && !startsAtFront() ? 1 + 0.46 * (clamp(1.32 / camera.aspect, 1, 2.7) - 1) : 1;
    }

    function shortestTurn(angle: number) {
        const scale = orbitScale();
        return Math.atan2(Math.sin(angle / scale), Math.cos(angle / scale)) * scale;
    }

    function angleAtStop(car: Car, goal: number) {
        // Test the arc once per stop. Sweeping the camera through a
        // garage wall would pull it in over the nearest open door.
        const reach = vehicles[car.vehicle].length / 2 + 11.5;
        let clear = 0;
        for (let i = 1; i <= 12; i++) {
            const swing = goal * i / 12;
            if (roomBehind(car, car.heading + swing, reach) < reach) break;
            clear = swing;
        }
        // Even beside a close wall, look past the corner of the cab.
        return Math.min(-0.15, clear);
    }

    function train(car: Car, dt: number, look: number, portrait: number, plane: ReturnType<typeof wheelPlane>) {
        const high = mode === 'Overhead';
        const half = vehicles[car.vehicle].length / 2;
        const swing = high ? 0 : orbit / orbitScale();
        const angle = follow + swing + look;
        camera.fov = (high ? 51 : 43) + Math.min(8, Math.abs(car.speed) * 0.34) + (portrait - 1) * 8;
        const halfWidth = camera.aspect * Math.tan(camera.fov * Math.PI / 360);
        const distance = half + Math.min(4.93, half) + Math.max(2.19, half * 0.209) / halfWidth;
        // A front three-quarter start swings through a full side view
        // during departure. Leave enough width for that turn on phones.
        const parked = (startsAtFront() ? Math.max(distance, (half + 1.4) / halfWidth) : distance) * zoom;
        const chase = half + (high ? 4 : Math.min(11.92, half * 2.14) * zoom + (portrait - 1) * 1.55);
        // At full zoom the nearest cab still fits the short edge of
        // the screen, including a narrow phone held in portrait.
        const close = half + Math.max(3.96, 1.34 / halfWidth);
        const radius = high ? chase : Math.max(close, chase + (parked - chase) * showcase);
        // Each cab reaches the corner separately. Follow the nearer one
        // so its sign stays in frame on a narrow phone.
        const cab = look ? car.rig.front.cab : car.rig.rear.cab;
        const shift = offset(cab, cab.heading, 0, look ? half : -half).x;
        const centre = offset(car, car.heading, shift * (high ? 0.5 : 0.74));
        const room = roomBehind(centre, angle, radius);
        clearance = Math.min(room, clearance + dt * 12);
        const eye = offset(centre, angle, 0, -clearance);
        // A side street can put the camera directly above the coupler.
        // Ease the target towards the centre as the view opens up.
        const reach = Math.min(radius, half + 6.2);
        const squeeze = high ? 0 : clamp((reach - clearance) / 6.2, 0, 1);
        // On a narrow screen, zoom toward the near cab so the outer
        // window and its rollsign stay in frame at a three-quarter angle.
        const blend = Math.max(0, 1 - zoom) * (portrait - 1);
        const fraction = half / radius + (1 - half / radius) * blend;
        const aim = high ? 3.3 : -showcase * half * Math.cos(swing) * fraction * (1 - squeeze);
        camera.fov += 24 * Math.sqrt(squeeze);
        const target = offset(centre, car.heading + look, 0, aim);
        // Rise above the roof as a house forces the camera closer.
        const lift = Math.sqrt(Math.max(0, reach ** 2 - clearance ** 2));
        // The lift protects the sight line near walls. In the open a
        // driver can drag down to platform height to inspect either cab.
        const top = Math.max(25.5, 2.68 * half);
        const y = Math.max(high ? top : height + (portrait - 1) * 0.68, Math.min(3.65, height) + 1.32 * lift);
        camera.position.set(eye.x, Math.max(plane.y + y, elevation(eye) + 0.59), eye.z);
        camera.lookAt(target.x, plane.y + (high ? 0 : 1.89 - showcase * 0.41), target.z);
        return clearance < room;
    }

    function update(car: Car, dt: number, backwards: boolean, plane: ReturnType<typeof wheelPlane>, suspension = levelBody) {
        let recovering = false;
        const speed = Math.abs(car.speed);
        const moving = speed > 0.2;
        if (!introduced) follow = car.heading;
        if (moving) introduced = true;
        const spring = 1 - Math.exp(-(6.6 - 3.4 * showcase) * dt);
        const delta = car.heading - follow;
        follow += Math.atan2(Math.sin(delta), Math.cos(delta)) * (1 - Math.exp(-14 * dt));
        if (car.doors === 'closed') curbOrbit = undefined;
        if (moving && !dragging) {
            framedByPlayer = false;
            showcase *= 1 - spring;
            orbit = shortestTurn(orbit) * (1 - spring);
            height += (profile.chase - height) * spring;
            zoom += (1 - zoom) * spring;
        } else if (mode === 'Chase' && profile.kind === 'rail' && car.doors !== 'closed' && !dragging && !framedByPlayer) {
            // The centred chase view hides the curb. Leave a hand-framed
            // close-up alone, including while the doors reverse direction.
            const settle = 1 - Math.exp(-3.5 * dt);
            showcase += (1 - showcase) * settle;
            curbOrbit ??= angleAtStop(car, profile.homeOrbit);
            orbit += shortestTurn(curbOrbit - orbit) * settle;
            height += (profile.parked - height) * settle;
        }
        const portrait = clamp(1.32 / camera.aspect, 1, 2.7);
        const look = backwards ? Math.PI : 0;
        if (profile.kind === 'rail') {
            if (mode === 'Driver') cab(car, backwards, plane, suspension);
            else recovering = train(car, dt, look, portrait, plane);
        } else if (mode === 'Driver') {
            const { x, y, z } = vehicles[car.vehicle].eye;
            const eye = offset(car, car.heading, x, -z);
            const goal = offset(car, car.heading + look, x, 24);
            camera.position.set(eye.x, plane.y + (backwards ? 1.35 : y), eye.z);
            const grade = (elevation(goal) - plane.y) * 0.54 + (backwards ? -1 : 1) * plane.pitch * 11;
            camera.lookAt(goal.x, plane.y + grade - 1.37, goal.z);
            camera.rotateZ(plane.roll * (backwards ? -0.55 : 0.55));
            camera.fov = 63 + Math.min(12, speed * 0.28);
        } else {
            const high = mode === 'Overhead';
            const swing = high ? 0 : orbit;
            // At the start the long axis of the car crosses the screen.
            // Fit it to the horizontal field of view, also after a rotation.
            camera.fov = (high ? 49 : 43) + Math.min(10, speed * 0.34) + (portrait - 1) * 7.6;
            const halfWidth = camera.aspect * Math.tan(camera.fov * Math.PI / 360);
            const parked = Math.max(4.45, (2.48 + 0.45 * camera.aspect) / halfWidth);
            const chase = (high ? 8.2 : 6.16 * zoom + speed * 0.019) * (1 + (portrait - 1) * 0.318);
            const radius = chase + (parked * zoom - chase) * showcase;
            const angle = follow + swing + look;
            // Pull in immediately at a wall and ease back on exit. Rise
            // above the car as the horizontal room runs out.
            const room = roomBehind(car, angle, radius);
            clearance = Math.min(room, clearance + dt * 8);
            recovering = clearance < room;
            const eye = offset(car, angle, 0, -clearance);
            const target = offset(car, car.heading + look, 0, high ? 3.2 : 0.85 * clamp(speed / 4, 0, 1));
            const lift = Math.sqrt(Math.max(0, Math.min(5.8, radius) ** 2 - clearance ** 2));
            const y = high ? 9.8 : Math.max(height + (portrait - 1) * 0.55, 1.1 + lift);
            const road = elevation(eye);
            const rise = high ? 0 : clamp(road - plane.y, -0.48, 0.48) * 0.58;
            camera.position.set(eye.x, Math.max(plane.y + y + rise, road + 0.44), eye.z);
            // Raise the horizon gradually on approach so the overhead
            // signals remain visible when waiting at a stop line.
            const signal = clamp((48 - distance(car, crossing)) / 28, 0, 1);
            const aim = high ? 0 : Math.min(1.18, 0.56 + y * 0.49) - (portrait - 1) * 0.095 + 0.43 * signal - 0.247 * showcase;
            const lookout = high ? 0 : clamp((height - 3) * 0.43, 0, 1.1);
            camera.lookAt(target.x, plane.y + aim + lookout, target.z);
        }
        camera.updateProjectionMatrix();
        return recovering;
    }

    function setZoom(value: number) {
        if (mode !== 'Chase') return;
        framedByPlayer = true;
        zoom = clamp(value, 0.59, 1.84);
    }

    return {
        camera, update, reset, cycle,
        resize(aspect: number) {
            // On rotation the parked clock can wake with dt = 0. Fit the
            // new frame immediately, still checking walls on the new ray.
            if (aspect !== camera.aspect) clearance = Infinity;
            camera.aspect = aspect;
        },
        drag(active: boolean) { dragging = active && mode === 'Chase'; },
        rotate(x: number, y: number) {
            if (!dragging) return;
            framedByPlayer = true;
            orbit += x * 0.007;
            height = clamp(height + y * profile.drag, profile.low, profile.high);
        },
        zoomBy(amount: number) { setZoom(zoom + amount * 0.00078); },
        magnify(factor: number) {
            if (factor > 0) setZoom(zoom / factor);
        },
    };
}
