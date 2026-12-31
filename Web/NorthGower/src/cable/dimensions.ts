// Powell 28 in metres at full size. The roster gives the overall envelope,
// gauge and line speed. Truck centres and the open/closed split are fitted
// to photographs. Local -Z is the white shield with the single headlamp.
const inch = 0.0254;
export const powell = {
    number: '28', scale: 1,
    length: 330 * inch, width: 96 * inch, height: 124.75 * inch, gauge: 42 * inch,
    truck: 2.343, axle: 0.51, radius: 0.318, cableSpeed: 9.5 * 0.44704,
    front: -4.035, partition: -0.664, cabinEnd: 3.084, rear: 4.054,
    floor: 0.686, sill: 1.462, eave: 2.512, halfCabin: 0.988,
    head: { x: 0, y: 1.021, z: -4.144 },
    tail: { x: 0, y: 2.743, z: 4.012 },
};
