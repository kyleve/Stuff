// Probe with the canvas Three.js will actually use. Unsupported browsers can
// skip downloading Three.js and building relief maps for every new design.
let surface: { canvas: HTMLCanvasElement; context: WebGL2RenderingContext } | null | undefined;

export function modelSurface() {
    if (surface !== undefined) return surface;
    const canvas = document.createElement('canvas');
    const context = canvas.getContext('webgl2', { alpha: true, antialias: true });
    surface = context ? { canvas, context } : null;
    canvas.addEventListener('webglcontextlost', () => { surface = undefined; }, { once: true });
    return surface;
}

export function sceneMode() {
    return modelSurface() ? '3d' : '2d';
}
