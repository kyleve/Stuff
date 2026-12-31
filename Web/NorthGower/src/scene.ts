import { Group, Matrix4, PCFShadowMap, Scene, WebGLRenderer } from 'three';
import { cameraOutput } from './cameraOutput.ts';
import { buildVehicle } from './car/model.ts';
import type { Vehicle } from './car/vehicles.ts';
import { wheelPlane, type Car } from './drive/car.ts';
import type { Conditions } from './drive/conditions.ts';
import { drivingView } from './drive/view.ts';
import { switchLights } from './rail/guide.ts';
import { trackwork } from './rail/trackwork.ts';
import { drivingResolution } from './resolution.ts';
import { brush } from './world/brush.ts';
import { campers } from './world/campers.ts';
import { crops } from './world/crops.ts';
import { daylight } from './world/daylight.ts';
import { culverts } from './world/drainage.ts';
import { terrain } from './world/elevation.ts';
import { facadeAtlas } from './world/facadeAtlas.ts';
import { glazing } from './world/facades.ts';
import { forest } from './world/forest.ts';
import { ground } from './world/ground.ts';
import { houses } from './world/houses.ts';
import { lamps } from './world/lamps.ts';
import { viewLayer } from './world/layers.ts';
import { roadMirror } from './world/roadMirror.ts';
import { seasons } from './world/seasons.ts';
import { sidewalks } from './world/sidewalks.ts';
import { signals } from './world/signals.ts';
import { skyline } from './world/skyline.ts';
import { woodland } from './world/woodland.ts';
import { snowbanks } from './world/snowbanks.ts';
import { streets } from './world/streets.ts';
import { tyreTracks } from './world/tracks.ts';
import { loadTextures } from './world/textures.ts';
import { verges } from './world/verges.ts';
import { weather } from './world/weather.ts';
import { streams } from './world/water.ts';
import { drivingHeight } from './world/walkways.ts';

interface DriveFrame {
    dt: number;
    seconds: number;
    backwards: boolean;
    preview: boolean;
    conditions: Conditions;
}

export async function createScene(
    canvas: HTMLCanvasElement,
    start: Car,
    initial: Conditions,
    { track, stage }: {
        track: <T>(request: Promise<T>) => Promise<T>;
        stage: (name: 'terrain' | 'village' | 'lighting') => Promise<void>;
    },
) {
    const renderer = new WebGLRenderer({ canvas, antialias: true, powerPreference: 'high-performance' });
    renderer.shadowMap.enabled = true;
    renderer.shadowMap.type = PCFShadowMap;
    const scene = new Scene();
    scene.matrixWorldAutoUpdate = false;
    const chassis = new Group();
    const body = new Matrix4();
    const leading = new Matrix4(), trailing = new Matrix4();
    const [textures, { surface: base, earth }, distant, panels] = await Promise.all([
        loadTextures(track),
        track(fetch(import.meta.env.BASE_URL + 'elevation.bin').then(terrain)),
        track(fetch(import.meta.env.BASE_URL + 'skyline.bin').then(skyline)),
        track(fetch(import.meta.env.BASE_URL + 'facades.bin').then(facadeAtlas)),
    ]);
    await stage('terrain');
    const elevation = drivingHeight(base);
    const view = drivingView(elevation);
    view.camera.layers.enable(viewLayer);
    const pipes = culverts(base).flat();
    const light = daylight(scene, textures.sky, elevation, renderer);
    const mirror = roadMirror(renderer, scene, view.camera, light.reflection.type, textures.lawnNormal);
    const year = seasons();
    const land = ground(textures, earth, pipes, distant.ground, mirror, year);
    await stage('village');
    const intersection = signals(base);
    const atmosphere = weather(chassis, textures.patches);
    const output = cameraOutput(renderer, scene, view.camera, light, atmosphere.air);
    scene.add(woodland(distant, earth, textures.woodland, light, year));
    const water = streams(textures, view.camera, light, year);
    const street = streets(base);
    const homes = houses(textures, base, panels, year, shader => glazing(shader, light));
    const lighting = lamps(view.camera, street.fixtures, homes.fixtures);
    // Keep spray, lighting and reflection cameras bound to a stable pose.
    // Build each detailed mesh only the first time its driver asks for it.
    const models = new Map<Vehicle, ReturnType<typeof buildVehicle>>();
    function prepareVehicle(vehicle: Vehicle) {
        let model = models.get(vehicle);
        if (!model) {
            model = buildVehicle(vehicle);
            for (const material of model.reflective) light.reflection.finish(material);
            models.set(vehicle, model);
        }
        return model;
    }
    let model = prepareVehicle(start.vehicle);
    chassis.add(model.chassis);
    const { layers: edge } = verges(textures, base, pipes);
    const fields = crops(textures, base, year.uniforms);
    const banks = snowbanks(base, textures.rockNormal);
    const tracks = tyreTracks(elevation);
    const railway = trackwork(base);
    const points = switchLights(base);
    scene.add(points.group);
    const surroundings = [
        land.turf, sidewalks(textures, base, year), street, homes, forest(textures, base, year),
        railway, campers(base), fields, banks, brush(textures, base, year), ...Object.values(edge),
    ];
    scene.add(chassis, lighting.group, land.plane, land.decks, water.group, intersection.group,
        atmosphere.veil, tracks.mesh, ...surroundings.map(s => s.group));

    const resolution = drivingResolution();
    function resize() {
        // A different viewport needs a new timing sample. It can fit
        // within the smaller budget even at the device's native scale.
        resolution.reset();
        sizeFrame();
    }
    function sizeFrame() {
        const width = canvas.clientWidth, height = canvas.clientHeight;
        const ratio = Math.min(devicePixelRatio, 2, Math.sqrt(resolution.pixels / (width * height)));
        const w = Math.round(width * ratio), h = Math.round(height * ratio);
        if (canvas.width !== w || canvas.height !== h) renderer.setSize(w, h, false);
        view.resize(width / height);
        output.resize();
    }
    function prepare(car: Car, { dt, backwards, seconds, conditions, preview }: DriveFrame) {
        const driving = !preview && car.speed !== 0;
        if (resolution.update(dt, driving)) sizeFrame();
        year.update(conditions.season);
        land.turf.group.visible = edge.shoulders.group.visible = !year.uniforms.winter.value;
        edge.leaves.group.visible = conditions.season === 'summer' || conditions.season === 'autumn';
        edge.autumn.group.visible = year.uniforms.autumn.value;
        banks.group.visible = year.uniforms.winter.value;
        railway.group.visible = !!car.journey;
        points.follow(car.journey);
        tracks.follow(car, !car.journey && year.uniforms.winter.value);
        fields.group.visible = !year.uniforms.winter.value;
        light.update(conditions);
        mirror.update(conditions, seconds);
        const plane = wheelPlane(car, elevation);
        chassis.position.set(car.x, plane.y, car.z);
        chassis.rotation.set(plane.pitch, -car.heading, plane.roll, 'YXZ');
        const nextModel = prepareVehicle(car.vehicle);
        const changed = nextModel !== model;
        if (changed) {
            chassis.remove(model.chassis);
            model = nextModel;
            chassis.add(model.chassis);
        }
        const ready = model.update(car, conditions.headlights, dt, preview || changed);
        const cameraMoving = view.update(car, dt, backwards, plane, model.suspension);
        const phase = intersection.update(car, seconds, conditions.lamps);
        land.follow(car);
        for (const item of surroundings) if (item.group.visible) item.follow(car, view.camera, seconds);
        // Spray follows the wheels, but the lenses and beams move with the suspension.
        chassis.updateMatrix();
        body.makeRotationFromQuaternion(model.suspension).premultiply(chassis.matrix);
        const { front, rear } = car.rig;
        leading.makeRotationY(-front.cab.heading).setPosition(front.cab.x, 0, front.cab.z).premultiply(body);
        trailing.makeRotationY(-rear.cab.heading).setPosition(rear.cab.x, 0, rear.cab.z).premultiply(body);
        lighting.update(car, conditions, ready, leading, trailing);
        const nextWeather = atmosphere.update(conditions, seconds, car, ready, leading);
        const illumination = { vehicle: car.vehicle, conditions, beams: ready, brakes: car.brakes, phase };
        const reflections = { seconds, light: illumination, driving, doors: car.doors };
        const creekHeldSince = water.follow(car, reflections);
        // The paint, puddles, creek and driver all see the same poses.
        // Update the scene graph once before any of those cameras draw.
        scene.updateMatrixWorld();
        // Keep the car out of its own reflection when the local probe refreshes.
        chassis.visible = false;
        const capturing = light.capture(car, illumination);
        chassis.visible = true;
        const next = Math.min(phase?.remaining ?? Infinity, conditions.nextSky ?? Infinity, nextWeather);
        return { next, cameraMoving, capturing, reflections, creekHeldSince };
    }

    // The first frame can reuse the nearby meshes and all six reflection
    // faces. Build them separately so the loader can paint between passes.
    await stage('lighting');
    view.reset(start);
    view.resize(canvas.clientWidth / canvas.clientHeight);
    prepare(start, { dt: 0, seconds: 0, backwards: false, conditions: initial, preview: true });
    return {
        view, resize, elevation, prepareVehicle,
        render(car: Car, state: DriveFrame) {
            const frame = prepare(car, state);
            mirror.capture(elevation(car) - 0.008, frame.reflections, frame.creekHeldSince);
            const nextMist = output.draw();
            return { next: Math.min(nextMist, frame.next), cameraMoving: frame.cameraMoving, capturing: frame.capturing };
        },
    };
}
