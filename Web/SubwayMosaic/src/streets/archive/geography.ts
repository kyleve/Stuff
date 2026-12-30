import type { City, Place } from './places.ts';

type Location = Pick<Place, 'longitude' | 'latitude'>;
export interface Point { x: number; y: number }
export interface Frame { center: Point; width: number; height: number; scale: number }

// The local TIGER/Line paths use a hundred thousand units per degree of
// latitude. Shorten longitude by the cosine of each city's latitude.
export function project(city: City, { longitude, latitude }: Location): Point {
    return city === 'nyc'
        ? { x: (longitude + 74.28) * 76000, y: (40.95 - latitude) * 100000 }
        : { x: (longitude + 122.53) * 79000, y: (37.84 - latitude) * 100000 };
}

export function screen({ x, y }: Point, { width, height, scale, center }: Frame) {
    return { x: width / 2 + (x - center.x) * scale, y: height / 2 + (y - center.y) * scale };
}

type Street = [number, number, number, string];
const layers = ['land', 'city', 'parks', 'local', 'main', 'trunk'] as const;
type Layer = typeof layers[number];

export async function geography(city: City, signal: AbortSignal) {
    const response = await fetch('streets/' + city + '.json', { signal });
    if (!response.ok) throw new Error('Street map unavailable');
    const data = await response.json() as Record<Layer, string> & { labels: unknown };
    signal.throwIfAborted();
    // Reject corrupt rows before caching a city. A bad label would
    // otherwise interrupt every draw once the map reached street level.
    const street = (row: unknown): row is Street => Array.isArray(row) && Number.isFinite(row[0])
        && Number.isFinite(row[1]) && Number.isFinite(row[2]) && typeof row[3] === 'string';
    if (!Array.isArray(data.labels) || !data.labels.every(street)) throw new Error('Invalid street labels');
    const paths = {} as Record<Layer, Path2D>;
    for (const key of layers) {
        if (typeof data[key] !== 'string' || !data[key]) throw new Error('Missing map layer');
        paths[key] = new Path2D(data[key]);
    }
    return { ...paths, labels: data.labels };
}

type Label = [string, number, number, 'area' | 'water' | 'park' | 'neighborhood', number?];
const captions: Record<City, Label[]> = {
    nyc: [
        ['Manhattan', -73.959, 40.795, 'area', -61],
        ['Brooklyn', -73.965, 40.642, 'area'],
        ['Queens', -73.838, 40.734, 'area'],
        ['The Bronx', -73.871, 40.848, 'area'],
        ['Staten Island', -74.143, 40.598, 'area', -26],
        ['New Jersey', -74.076, 40.762, 'area'],
        ['Upper Bay', -74.045, 40.664, 'water'],
        ['Hudson River', -74.012, 40.76, 'water', -66],
        ['East River', -73.957, 40.741, 'water', -52],
        ['Jamaica Bay', -73.838, 40.616, 'water'],
        ['Central Park', -73.966, 40.781, 'park', -61],
        ['Prospect Park', -73.9665, 40.66, 'park'],
        ['Greenwich Village', -73.999, 40.734, 'neighborhood'],
        ['East Village', -73.983, 40.728, 'neighborhood'],
        ['SoHo', -74.001, 40.7236, 'neighborhood'],
        ['Tribeca', -74.009, 40.718, 'neighborhood'],
        ['Lower East Side', -73.9865, 40.7178, 'neighborhood'],
        ['Chinatown', -73.997, 40.716, 'neighborhood'],
        ['Upper East Side', -73.959, 40.773, 'neighborhood'],
        ['Upper West Side', -73.977, 40.788, 'neighborhood'],
        ['Midtown', -73.983, 40.756, 'neighborhood'],
        ['Harlem', -73.946, 40.813, 'neighborhood'],
        ['Long Island City', -73.946, 40.748, 'neighborhood'],
        ['Jackson Heights', -73.882, 40.755, 'neighborhood'],
        ['Jamaica', -73.802, 40.704, 'neighborhood'],
        ['Astoria', -73.919, 40.764, 'neighborhood'],
        ['Williamsburg', -73.954, 40.713, 'neighborhood'],
        ['DUMBO', -73.989, 40.702, 'neighborhood'],
        ['Brooklyn Heights', -73.994, 40.695, 'neighborhood'],
        ['Bedford-Stuyvesant', -73.94, 40.687, 'neighborhood'],
        ['South Beach', -74.075, 40.587, 'neighborhood'],
    ],
    sf: [
        ['San Francisco Bay', -122.376, 37.786, 'water', -65],
        ['Pacific Ocean', -122.52, 37.771, 'water', -85],
        ['Golden Gate Park', -122.48, 37.769, 'park', -4],
        ['Presidio', -122.465, 37.799, 'park', -12],
        ['Marina', -122.44, 37.802, 'area'],
        ['Russian Hill', -122.422, 37.798, 'area'],
        ['North Beach', -122.409, 37.803, 'neighborhood'],
        ['Chinatown', -122.407, 37.794, 'neighborhood'],
        ['Richmond', -122.484, 37.78, 'area'],
        ['Western Addition', -122.437, 37.78, 'neighborhood'],
        ['Mission Bay', -122.391, 37.77, 'neighborhood'],
        ['SoMa', -122.408, 37.778, 'area'],
        ['Haight-Ashbury', -122.446, 37.77, 'neighborhood'],
        ['Sunset', -122.486, 37.753, 'area'],
        ['The Castro', -122.436, 37.76, 'neighborhood'],
        ['Mission', -122.416, 37.758, 'area'],
        ['Twin Peaks', -122.449, 37.752, 'neighborhood'],
        ['Noe Valley', -122.432, 37.748, 'neighborhood'],
        ['Potrero Hill', -122.399, 37.757, 'neighborhood'],
        ['Bernal Heights', -122.415, 37.739, 'neighborhood'],
        ['Excelsior', -122.429, 37.723, 'area'],
        ['Bayview', -122.39, 37.73, 'area'],
    ],
};

export interface Box { x: number; y: number; width: number; height: number }
export function overlaps(a: Box, b: Box) {
    return a.x < b.x + b.width && b.x < a.x + a.width && a.y < b.y + b.height && b.y < a.y + a.height;
}

type Geography = Awaited<ReturnType<typeof geography>>;

export function drawGeography(ctx: CanvasRenderingContext2D, city: City, data: Geography, frame: Frame, occupied: Box[]) {
    const { width, height, center, scale } = frame;
    ctx.fillStyle = '#bcd9e2';
    ctx.fillRect(0, 0, width, height);
    ctx.save();
    ctx.translate(width / 2 - center.x * scale, height / 2 - center.y * scale);
    ctx.scale(scale, scale);
    function area(path: Path2D, fill: string) {
        ctx.fillStyle = fill;
        ctx.fill(path, 'evenodd');
    }
    area(data.land, '#edece4');
    area(data.city, '#e7e3d9');
    area(data.parks, '#c4d9b8');
    ctx.lineJoin = 'round';
    function road(path: Path2D, thickness: number, color: string) {
        ctx.strokeStyle = color;
        ctx.lineWidth = thickness / scale;
        ctx.stroke(path);
    }
    const size = Math.min(scale * 11, 13);
    road(data.local, Math.max(.55, size), '#fffefa');
    if (scale > .08) road(data.main, size * 1.65 + 2, '#d8d4c6');
    road(data.main, Math.max(1.2, size * 1.65), '#fffef9');
    road(data.trunk, Math.max(2.3, size * 1.8 + 2), '#d4cbaf');
    road(data.trunk, Math.max(1.35, size * 1.8), '#fff5d8');
    ctx.restore();

    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    ctx.lineJoin = 'round';
    function label(title: string, p: Point, angle: number, size: number, color: string, weight: string, halo: string) {
        if (p.x < 0 || p.x > width || p.y < 0 || p.y > height) return;
        ctx.font = weight + ' ' + size + 'px Helvetica, Arial, sans-serif';
        const radians = angle * Math.PI / 180;
        const length = ctx.measureText(title).width;
        const w = Math.abs(Math.cos(radians)) * length + size + 8;
        const h = Math.abs(Math.sin(radians)) * length + size + 6;
        const box = { x: p.x - w / 2, y: p.y - h / 2, width: w, height: h };
        if (box.x < 0 || box.y < 0 || box.x + w > width || box.y + h > height || occupied.some(b => overlaps(b, box))) return;
        occupied.push(box);
        ctx.save();
        ctx.translate(p.x, p.y);
        ctx.rotate(radians);
        ctx.fillStyle = color;
        ctx.strokeStyle = halo;
        ctx.lineWidth = 3;
        ctx.strokeText(title, 0, 0);
        ctx.fillText(title, 0, 0);
        ctx.restore();
    }
    for (const [title, longitude, latitude, kind, angle = 0] of captions[city]) {
        const p = screen(project(city, { longitude, latitude }), frame);
        if (kind === 'water') label(title, p, angle, 15, '#497989', 'italic', '#bcd9e2');
        else if (kind === 'park' && scale > .037) label(title, p, angle, 13, '#456a47', '600', '#d8e7c9');
        else if (kind === 'area' && scale < .19) label(title.toUpperCase(), p, angle, 14, '#696c68', '700', '#f9f8f0');
        else if (kind === 'neighborhood' && scale > .085) label(title, p, angle, 14, '#6b706d', '700', '#f9f8f0');
    }
    if (scale < .12) return;
    const seen = new Set<string>();
    for (const [x, y, rotation, text] of data.labels) {
        if (seen.has(text)) continue;
        const count = occupied.length;
        label(text, screen({ x, y }, frame), rotation, 12, '#646460', '500', '#fffefa');
        if (occupied.length !== count) seen.add(text);
    }
}
