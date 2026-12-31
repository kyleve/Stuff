// CAF Urbos 100 for Amsterdam. Model in metres, then scale the whole
// vehicle once like the R68. Traminfo lists section lengths including
// the joints, clear openings and the centre of each door from the nose.
const halfLength = 15;
const inner = 4.5 / 2;
const endDoor = halfLength - 2.89;
export const tram = {
    scale: 0.8, length: 2 * halfLength, width: 2.4, height: 3.405, floor: 0.31,
    inner, outer: inner + 5.512, gap: 0.675, truck: 10.12, gauge: 1.435, radius: 0.295,
    single: { centre: endDoor, clear: 0.7, leaves: 1 },
    double: { centre: endDoor - 8.3125, clear: 1.3, leaves: 2 },
    cab: halfLength - 2.288, sill: 1.14, lintel: 2.67, screen: 3.184, skirt: 0.72,
    waist: 1.177, rake: 0.36,
    lamp: { x: 0.555, y: 0.914 },
};

// The glass leans back and wraps around both corners. Below the sill
// the nose is almost plumb, with a slight return under the blue apron.
export function nose(x: number, y: number) {
    const t = Math.abs(x) / (tram.width / 2);
    const cowl = 0.176 * Math.max(0, Math.min(y, tram.waist) - 0.54);
    const setback = tram.rake * Math.max(0, y - tram.waist);
    return tram.length / 2 - cowl - setback - 0.16 * Math.max(0, 0.54 - y)
        - 0.168 * t * t - 0.42 * t ** 6;
}
