import { PCFShadowMap, Scene, WebGLRenderer } from 'three';
import { cameraOutput } from './cameraOutput.ts';
import { opel } from './car/opel.ts';
import { castShadows } from './car/shadows.ts';
import { wheelPlane, type Car } from './drive/car.ts';
import { drivingView } from './drive/view.ts';
import { brush } from './world/brush.ts';
import { campers } from './world/campers.ts';
import { crops } from './world/crops.ts';
import { daylight, sun } from './world/daylight.ts';
import { culverts } from './world/drainage.ts';
import { terrain } from './world/elevation.ts';
import { facadeAtlas } from './world/facadeAtlas.ts';
import { forest } from './world/forest.ts';
import { ground } from './world/ground.ts';
import { houses } from './world/houses.ts';
import { shadowLayer, viewLayer } from './world/layers.ts';
import { sidewalks } from './world/sidewalks.ts';
import { signals } from './world/signals.ts';
import { skyline } from './world/skyline.ts';
import { woodland } from './world/woodland.ts';
import { streets } from './world/streets.ts';
import { loadTextures } from './world/textures.ts';
import { verges } from './world/verges.ts';
import { streams } from './world/water.ts';
import { drivingHeight } from './world/walkways.ts';

export async function createScene(
    canvas: HTMLCanvasElement,
    start: Car,
    { track, stage }: {
        track: <T>(request: Promise<T>) => Promise<T>;
        stage: (name: 'terrain' | 'village' | 'lighting') => Promise<void>;
    },
) {
    const renderer = new WebGLRenderer({ canvas, antialias: true, powerPreference: 'high-performance' });
    renderer.shadowMap.enabled = true;
    renderer.shadowMap.type = PCFShadowMap;
    const scene = new Scene();
    const model = opel();
    castShadows(model.chassis, shadowLayer);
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
    const output = cameraOutput(renderer, scene, view.camera, sun);
    const pipes = culverts(base).flat();
    const land = ground(textures, earth, pipes, distant.ground);
    scene.add(woodland(distant, earth, textures.woodland, sun));
    await stage('village');
    const intersection = signals(base);
    const light = daylight(scene, textures.sky, elevation, renderer);
    const water = streams(textures, view.camera, light.reflection.type);
    for (const material of model.reflective) light.reflection.finish(material);
    const surroundings = [
        land.turf, sidewalks(textures, base), streets(base), houses(textures, base, light.reflection, panels), forest(textures, base),
        campers(base), crops(textures, base), brush(textures, base), ...verges(textures, base, pipes),
    ];
    scene.add(model.chassis, land.plane, land.decks, water.group, intersection.group, ...surroundings.map(s => s.group));

    function resize() {
        const width = canvas.clientWidth, height = canvas.clientHeight;
        const ratio = Math.min(devicePixelRatio, 2, Math.sqrt(2600000 / (width * height)));
        renderer.setSize(Math.round(width * ratio), Math.round(height * ratio), false);
        view.resize(width / height);
        output.resize();
    }
    function prepare(car: Car, dt: number, backwards: boolean, seconds: number) {
        const plane = wheelPlane(car, elevation);
        const cameraMoving = view.update(car, dt, backwards, plane);
        const nextSignal = intersection.update(car, seconds);
        land.follow(car);
        water.follow(car, seconds);
        for (const item of surroundings) item.follow(car, view.camera, seconds);
        // Keep the car out of its own reflection when the local probe refreshes.
        model.chassis.visible = false;
        light.follow(car);
        model.chassis.visible = true;
        model.chassis.position.set(car.x, plane.y, car.z);
        model.chassis.rotation.set(plane.pitch, -car.heading, plane.roll, 'YXZ');
        return { nextSignal, cameraMoving };
    }

    // The first frame can reuse the nearby meshes and all six reflection
    // faces. Build them separately so the loader can paint between passes.
    await stage('lighting');
    view.reset(start);
    view.resize(canvas.clientWidth / canvas.clientHeight);
    prepare(start, 0, false, 0);
    return {
        view, resize, elevation,
        render(car: Car, dt: number, backwards: boolean, headlights: boolean, seconds: number) {
            const frame = prepare(car, dt, backwards, seconds);
            model.update(car, headlights, dt);
            output.draw();
            return frame;
        },
    };
}
