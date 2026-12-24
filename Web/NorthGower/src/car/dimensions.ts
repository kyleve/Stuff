// Metres on the 1971 GT. Positive local z points towards the tail.
export const wheelbase = 2.43;
export const track = 1.314;
// The custom car sits on narrow front tyres and taller, wider rears.
// Keep the wheel openings and their painted surrounds on these same centres.
export const front = {
    z: -wheelbase / 2, radius: 0.285, halfWidth: 0.078, rim: 0.205,
    arch: { radius: 0.341, base: 0.296, rise: 0.319, band: 0.057 },
};
export const rear = {
    z: wheelbase / 2, radius: 0.342, halfWidth: 0.133, rim: 0.225,
    arch: { radius: 0.381, base: 0.318, rise: 0.342, band: 0.075 },
};
export const axles = [front, rear];
export type Axle = typeof front;
