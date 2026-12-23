import { PCFShadowMap, Scene, WebGLRenderer } from 'three';
import { opel } from './car/opel.ts';
import type { Car } from './drive/car.ts';
import { drivingView } from './drive/view.ts';
import { daylight } from './world/daylight.ts';
import { forest } from './world/forest.ts';
import { ground } from './world/ground.ts';
import { houses } from './world/houses.ts';
import { streets } from './world/streets.ts';
import { loadTextures } from './world/textures.ts';
import { verges } from './world/verges.ts';

export async function createScene(canvas: HTMLCanvasElement) {
    const renderer = new WebGLRenderer({ canvas, antialias: true, powerPreference: 'high-performance' });
    renderer.shadowMap.enabled = true;
    renderer.shadowMap.type = PCFShadowMap;
    const scene = new Scene();
    const view = drivingView();
    const model = opel();
    const textures = await loadTextures();
    const land = ground(textures);
    const surroundings = [streets(), houses(textures), forest(textures), ...verges()];
    scene.add(model.chassis, land.plane, ...surroundings.map(s => s.group));
    const light = daylight(scene, textures.sky);

    function resize() {
        const width = canvas.clientWidth, height = canvas.clientHeight;
        const ratio = Math.min(devicePixelRatio, 2, Math.sqrt(2600000 / (width * height)));
        renderer.setSize(Math.round(width * ratio), Math.round(height * ratio), false);
        view.camera.aspect = width / height;
    }
    resize();
    return {
        view, resize,
        render(car: Car, dt: number, backwards: boolean, headlights: boolean) {
            view.update(car, dt, backwards);
            land.follow(car);
            for (const item of surroundings) item.follow(car, view.camera);
            // Keep the car out of its own reflection when the local probe refreshes.
            model.chassis.visible = false;
            light.follow(car, view.camera, renderer);
            model.chassis.visible = true;
            model.update(car, headlights, dt);
            renderer.render(scene, view.camera);
        },
    };
}
