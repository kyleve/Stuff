// CAF Urbos 100 for Amsterdam. Model in metres, then scale the whole
// vehicle once like the R68. Hinge and truck centres are photo estimates.
export const tram = {
    scale: 0.8, length: 30, width: 2.4, height: 3.52, floor: 0.31,
    inner: 2.15, outer: 7.75, gap: 0.57, truck: 9.78, gauge: 1.435, radius: 0.295,
    cab: 12.57, sill: 1.14, lintel: 2.67, screen: 3.26, skirt: 0.72,
    lamp: { x: 0.787, y: 0.941 },
};

// The glass leans back and wraps around both corners. Below the sill
// the nose is almost plumb, with a slight return under the blue apron.
export function nose(x: number, y: number) {
    const t = Math.abs(x) / (tram.width / 2);
    return tram.length / 2 - 0.176 * Math.max(0, y - tram.sill) - 0.16 * Math.max(0, 0.54 - y)
        - 0.168 * t * t - 0.42 * t ** 6;
}
