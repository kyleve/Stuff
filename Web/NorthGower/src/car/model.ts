import { mapMuni } from '../muni/dimensions.ts';
import { lightRail } from '../muni/muni.ts';
import { r68 } from '../r68/r68.ts';
import { gvb15g } from '../tram/tram.ts';
import { shadowLayer } from '../world/layers.ts';
import { opel } from './opel.ts';
import { castShadows } from './shadows.ts';
import type { Vehicle } from './vehicles.ts';

const builders = {
    opel, r68, gvb15g,
    ...mapMuni(car => () => lightRail(car)),
};

export function buildVehicle(vehicle: Vehicle) {
    const model = builders[vehicle]();
    castShadows(model.chassis, shadowLayer);
    // Keep the scene's light count fixed across dusk. Three already
    // detects when a lamp is dark, out of range or aimed away. Skip
    // evaluating the metal and clear coat for those lights.
    for (const material of Object.values(model.materials)) {
        material.onBeforeCompile = shader => {
            shader.fragmentShader = shader.fragmentShader.replace('#include <lights_fragment_begin>', `
                #undef RE_Direct
                #define RE_Direct if (directLight.visible) RE_Direct_Physical
                #include <lights_fragment_begin>
            `);
        };
    }
    return model;
}
