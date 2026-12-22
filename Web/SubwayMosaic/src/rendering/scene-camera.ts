import { MathUtils, PerspectiveCamera } from 'three';
import type { BaySign } from '../signs/bay/bay-art.ts';
import type { Size } from './size.ts';

// Keep the same viewpoint when a wallpaper spans multiple GPU render tiles.
export function sceneCamera(view: BaySign['view'], aspect: number, wall: boolean, margin: number) {
    const camera = new PerspectiveCamera(40, aspect, .1, 260);
    const size = wall ? 1 + (margin - 1) * .095 : 1;
    if (view === 'led') {
        camera.position.z = 6;
        // Match the 2D proof at the default margin (1.32 cabinet heights).
        const halfHeight = wall ? Math.max(.91 * 1.32, 2.96 / aspect) * size : Math.max(.97, 2.63 / aspect);
        camera.fov = MathUtils.radToDeg(2 * Math.atan(halfHeight / 6));
    } else {
        // Face the diffuser head-on. Stepping back keeps the 6.6-wide
        // casing at about 80% of the default frame, including both ends.
        camera.position.z = 10.5;
        const halfWidth = wall ? 3.675 + margin * .48 : 3.53;
        const halfHeight = halfWidth * Math.max(1 / aspect, .255);
        camera.fov = MathUtils.radToDeg(2 * Math.atan(halfHeight / camera.position.z));
    }
    camera.updateProjectionMatrix();
    return camera;
}

// Both boards of a rail sign share this camera. Fit the taller or wider
// envelope before applying the margin, just as in the 2D preview.
export function panelCamera(bounds: Size, aspect: number, wall: boolean, margin: number, reserveClock: boolean) {
    const { width, height } = bounds;
    const distance = Math.max(6, 1.5 * Math.max(width, height));
    const padding = 1 + (margin - 1) * .095;
    // The camera drops the center to 57% on a phone wallpaper. At zero
    // margin the lettering still needs to clear the top third for the clock.
    const vertical = reserveClock ? height / (2 * (.57 - 1 / 3)) * (1 + margin * .095)
        : height * 1.32 * padding;
    const extent = wall ? Math.max(width * 1.15 / aspect * padding, vertical)
        : Math.max(width / aspect, height) * 1.1;
    const camera = new PerspectiveCamera(MathUtils.radToDeg(2 * Math.atan(extent / (2 * distance))), aspect, .1, 500);
    camera.position.z = distance;
    return camera;
}
