// NYCT R68 drawing. Lengths are metres before the uniform scale to fit
// the streets. The front curvature is estimated from three-quarter views.
const inch = 0.0254;
export const rail = {
    scale: 0.8, length: 75 * 12 * inch, width: 120 * inch, height: 145.5 * inch,
    truck: 54 * 6 * inch, axle: 41 * inch, radius: 17 * inch, gauge: 56.5 * inch,
    doorPitch: 218.25 * inch, doorWidth: 50 * inch, floor: 45.5 * inch, doorHeight: 75 * inch,
    halfBody: 1.486, eave: 3.328, skirt: 0.947, endWall: 11.02, brow: 1.272,
};

// The door jambs project ahead of the outer window posts. The front
// stamping, roof and lamp origins all meet this same shallow parabola.
const bow = 0.158 / rail.brow ** 2;
export function cabDepth(x: number) {
    return rail.endWall - bow * x * x;
}
export function cabSlope(x: number) {
    return -2 * bow * x;
}
