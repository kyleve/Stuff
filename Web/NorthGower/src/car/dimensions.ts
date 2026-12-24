// Metres on the 1971 GT. Positive local z points towards the tail.
export const wheelbase = 2.43;
// The custom car sits on narrow front tyres and taller, wider rears.
// Keep the wheel openings and their painted surrounds on these same centres.
export const front = {
    z: -wheelbase / 2, track: 1.314, radius: 0.285, halfWidth: 0.078, rim: 0.205,
    arch: { radius: 0.341, base: 0.282, rise: 0.316, band: 0.059 },
};
export const rear = {
    z: wheelbase / 2, track: 1.18, radius: 0.342, halfWidth: 0.199, rim: 0.225,
    arch: { radius: 0.381, base: 0.311, rise: 0.34, band: 0.075 },
};
export const exhaust = { offset: 0.135, radius: 0.034, height: 0.296 };
export const axles = [front, rear];
export type Axle = typeof front;
