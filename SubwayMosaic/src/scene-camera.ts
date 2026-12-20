import { MathUtils, PerspectiveCamera } from 'three';
import type { BaySign } from './bay-art.ts';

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
