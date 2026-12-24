export const northGower = { latitude: 45.1375, longitude: -75.711 };

const localTime = new Intl.DateTimeFormat('en-CA', {
    timeZone: 'America/Toronto', hour: 'numeric', minute: '2-digit', hour12: true,
});

export function villageTime(epoch: number) {
    return localTime.format(epoch);
}

const degree = Math.PI / 180;
const latitude = northGower.latitude * degree;
const { sin, cos, PI } = Math;

// NOAA's fractional-year approximation uses the equation of time to convert
// longitude and UTC into apparent solar time. Civil time (including DST) is
// only for the driver's clock. Our street grid is east +X and south +Z.
// https://gml.noaa.gov/grad/solcalc/solareqns.PDF
export function sunAt(epoch: number) {
    const year = new Date(epoch).getUTCFullYear();
    const start = Date.UTC(year, 0, 1);
    const yearLength = Date.UTC(year + 1, 0, 1) - start;
    const g = 2 * PI * (epoch - start - 43200000) / yearLength;
    const minutes = 229.18 * (0.000075 + 0.001868 * cos(g) - 0.032077 * sin(g)
        - 0.014615 * cos(2 * g) - 0.040849 * sin(2 * g));
    const declination = 0.006918 - 0.399912 * cos(g) + 0.070257 * sin(g)
        - 0.006758 * cos(2 * g) + 0.000907 * sin(2 * g)
        - 0.002697 * cos(3 * g) + 0.00148 * sin(3 * g);
    const hour = ((epoch % 86400000 / 60000 + minutes) / 4 + northGower.longitude - 180) * degree;
    const meridian = cos(declination) * cos(hour);
    const x = -cos(declination) * sin(hour);
    const y = sin(latitude) * sin(declination) + cos(latitude) * meridian;
    const z = sin(latitude) * meridian - cos(latitude) * sin(declination);
    return { x, y, z, altitude: Math.asin(y) / degree };
}

export function sunPosition(altitude: number, bearing: number) {
    const h = altitude * degree, a = bearing * degree;
    return { x: sin(a) * cos(h), y: sin(h), z: -cos(a) * cos(h), altitude };
}
