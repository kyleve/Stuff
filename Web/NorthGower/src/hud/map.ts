import { vehicles } from '../car/vehicles.ts';
import { routePreview } from '../rail/journey.ts';
import type { Car } from '../drive/car.ts';
import type { Elevation } from '../world/elevation.ts';
import { structures, yard } from '../world/buildings.ts';
import { fields } from '../world/fields.ts';
import { locationName, pins, creekStart, starts } from '../world/locations.ts';
import { parkSurfaces } from '../world/parkPaint.ts';
import { parkingLots } from '../world/parking.ts';
import { waterways } from '../world/waterways.ts';
import { distance, mix, nearestRoad, paving, turningCircles, type Point, type Pose } from '../world/roads.ts';
import { destinations, laneStart } from '../world/starts.ts';
import { northGower } from '../world/sun.ts';
import { walkways } from '../world/walkways.ts';

function path(points: Point[]) {
    const line = new Path2D();
    for (const p of points) line.lineTo(p.x, p.z);
    return line;
}

const farms = new Map<string, Path2D>();
for (const { crop, rings } of fields) {
    const color = crop === 'corn' ? '#81964938' : crop === 'soy' ? '#b7955035' : '#ccb57136';
    const area = farms.get(color) ?? new Path2D();
    for (const ring of rings) area.addPath(path(ring.map(([x, z]) => ({ x, z }))));
    farms.set(color, area);
}

const water = new Path2D();
for (const { banks } of waterways) {
    for (const ring of banks) {
        const edge = path(ring);
        edge.closePath();
        water.addPath(edge);
    }
}
const courts = parkSurfaces.map(({ edge, color }) => ({ outline: path(edge), color }));
const lots = parkingLots.map(lot => {
    const fill = path(lot.edge);
    for (const island of lot.islands ?? []) fill.addPath(path(island));
    return fill;
});
const paths = new Path2D();
for (const { corners: [a, b, c, d], first } of walkways) {
    if (first) {
        const start = mix(a, b, 0.5);
        paths.moveTo(start.x, start.z);
    }
    const end = mix(c, d, 0.5);
    paths.lineTo(end.x, end.z);
}
const footprints = new Path2D();
for (const h of structures) {
    if (h.radius !== undefined) {
        footprints.moveTo(h.x + h.radius, h.z);
        footprints.arc(h.x, h.z, h.radius, 0, Math.PI * 2);
        continue;
    }
    const w = h.width / 2, d = h.depth / 2;
    footprints.addPath(path([yard(h, -w, -d), yard(h, w, -d), yard(h, w, d), yard(h, -w, d)]));
}
const roadsByName = new Map<string, Path2D>();
for (const { name, points } of paving) {
    const curve = roadsByName.get(name) ?? new Path2D();
    curve.addPath(path(points));
    roadsByName.set(name, curve);
}

function drawStreets(ctx: CanvasRenderingContext2D, scale: number, width: number, selected?: string) {
    for (const [color, area] of farms) {
        ctx.fillStyle = color;
        ctx.fill(area, 'evenodd');
    }
    ctx.strokeStyle = ctx.fillStyle = '#449fb6';
    ctx.lineWidth = 1.65 / scale;
    ctx.fill(water);
    ctx.stroke(water);
    for (const { outline, color } of courts) {
        ctx.fillStyle = color;
        ctx.fill(outline);
    }
    ctx.fillStyle = '#c7d6e329';
    ctx.fill(footprints);
    ctx.fillStyle = '#468dc5';
    for (const lot of lots) ctx.fill(lot, 'evenodd');
    ctx.lineCap = ctx.lineJoin = 'round';
    function circles(color: string, border: number, street?: string) {
        ctx.fillStyle = color;
        for (const c of turningCircles) {
            if (street && street !== c.name) continue;
            ctx.beginPath();
            ctx.arc(c.x, c.z, c.radius + border / scale, 0, 2 * Math.PI);
            ctx.fill();
        }
    }
    for (const [weight, color] of [[width + 2.8, '#090e15ac'], [width, '#d9dee1']] as const) {
        ctx.lineWidth = weight / scale;
        ctx.strokeStyle = color;
        for (const road of roadsByName.values()) ctx.stroke(road);
        circles(color, (weight - width) / 2);
    }
    if (selected && roadsByName.has(selected)) {
        ctx.strokeStyle = '#ff822f';
        ctx.lineWidth = (width + 1.6) / scale;
        ctx.stroke(roadsByName.get(selected)!);
        circles(ctx.strokeStyle, 0.8, selected);
    }
}

const chevron = new Path2D('M0 -13L10 11 0 7 -10 11Z');

function arrow(ctx: CanvasRenderingContext2D, car: Pose, size: number) {
    ctx.save();
    ctx.translate(car.x, car.z);
    ctx.rotate(car.heading);
    ctx.scale(size / 20, size / 20);
    ctx.fillStyle = '#ff701c';
    ctx.lineJoin = 'round';
    ctx.lineWidth = 2;
    ctx.strokeStyle = '#fff';
    ctx.shadowColor = '#050607';
    ctx.shadowBlur = 7;
    ctx.stroke(chevron);
    ctx.fill(chevron);
    ctx.restore();
}

// The radar stays north-up. Pan over a larger drawing of the streets
// instead of tracing every road, field and sidewalk each time the car moves.
function radarStreets(size: number, scale: number) {
    const tile = document.createElement('canvas');
    tile.width = tile.height = size * 2;
    const ctx = tile.getContext('2d')!;
    let centre: Point = { x: Infinity, z: Infinity };
    return (target: CanvasRenderingContext2D, car: Point) => {
        if (distance(centre, car) * scale >= size / 2 - 1) {
            centre = { x: car.x, z: car.z };
            ctx.clearRect(0, 0, tile.width, tile.height);
            ctx.save();
            ctx.translate(size, size);
            ctx.scale(scale, scale);
            ctx.translate(-centre.x, -centre.z);
            ctx.strokeStyle = '#8ccebd';
            ctx.lineWidth = 2.8 / scale;
            ctx.setLineDash([7, 6]);
            ctx.stroke(paths);
            ctx.setLineDash([]);
            drawStreets(ctx, scale, 11);
            ctx.restore();
        }
        target.drawImage(tile, (centre.x - car.x) * scale - size, (centre.z - car.z) * scale - size);
    };
}

function traceRoute(ctx: CanvasRenderingContext2D, car: Car, width: number) {
    if (!car.journey) return;
    const line = path(routePreview(car.journey, vehicles[car.vehicle].length / 2));
    ctx.save();
    ctx.lineCap = ctx.lineJoin = 'round';
    ctx.strokeStyle = '#271810';
    ctx.lineWidth = width * 1.55;
    ctx.stroke(line);
    ctx.strokeStyle = '#ff9b43';
    ctx.lineWidth = width;
    ctx.stroke(line);
    ctx.restore();
}

export function radar(elevation: Elevation) {
    const canvas = document.querySelector<HTMLCanvasElement>('#radar')!;
    const ctx = canvas.getContext('2d')!;
    const street = document.querySelector('#street')!;
    const level = document.querySelector('#elevation')!;
    const middle = canvas.width / 2;
    const scale = canvas.width / 488;
    const streets = radarStreets(canvas.width, scale);
    let last: Pose = { x: Infinity, z: Infinity, heading: 0 };
    let route: Car['journey'];
    return (car: Car) => {
        const changed = route?.settings !== car.journey?.settings || route?.backing !== car.journey?.backing;
        if (!changed && distance(car, last) < 0.55 && Math.abs(last.heading - car.heading) < 0.015) return;
        route = car.journey ? { ...car.journey } : undefined;
        last = { x: car.x, z: car.z, heading: car.heading };
        const current = locationName(car);
        if (current !== street.textContent) street.textContent = current;
        const altitude = '· ' + elevation(car).toFixed(1) + ' m';
        if (altitude !== level.textContent) level.textContent = altitude;
        ctx.setTransform(1, 0, 0, 1, 0, 0);
        ctx.clearRect(0, 0, canvas.width, canvas.height);
        ctx.translate(middle, middle);
        streets(ctx, car);
        ctx.save();
        ctx.scale(scale, scale);
        ctx.translate(-car.x, -car.z);
        traceRoute(ctx, car, 8);
        ctx.restore();
        arrow(ctx, { x: 0, z: 0, heading: car.heading }, 48);
        ctx.beginPath();
        ctx.arc(0, 16 - middle, 25, 0, Math.PI * 2);
        ctx.fillStyle = '#151a21';
        ctx.fill();
        ctx.font = '600 30px Barlow, sans-serif';
        ctx.fillStyle = '#fff';
        ctx.textAlign = 'center';
        ctx.fillText('N', 0, 33 - middle);
    };
}

function labelRoads(ctx: CanvasRenderingContext2D, scale: number) {
    if (scale < 0.067) return;
    ctx.font = '600 ' + 12 / scale + 'px Barlow, sans-serif';
    ctx.textAlign = 'center';
    ctx.lineWidth = 4 / scale;
    ctx.strokeStyle = '#222b30';
    ctx.fillStyle = '#f3f4f7';
    for (const street of destinations) {
        if (!street.label) continue;
        ctx.save();
        const { centre, angle } = street.label;
        ctx.translate(centre.x, centre.z);
        ctx.rotate(angle);
        const name = street.name.replace('Drive', 'Dr').replace('Road', 'Rd');
        ctx.strokeText(name, 0, -8 / scale);
        ctx.fillText(name, 0, -8 / scale);
        ctx.restore();
    }
}

// Invert the local projection without making a network request. Both
// providers get the simulated position only when the driver follows a link.
function streetViews({ x, z, heading }: Pose) {
    const latitude = (northGower.latitude - z / 111133).toFixed(6);
    const longitude = (northGower.longitude + x / 78666).toFixed(6);
    const degrees = Math.round(heading * 180 / Math.PI);
    const query = new URLSearchParams({
        api: '1', map_action: 'pano', viewpoint: latitude + ',' + longitude,
        heading: String((degrees % 360 + 360) % 360), pitch: '0', fov: '75',
    });
    return {
        google: 'https://www.google.com/maps/@?' + query.toString(),
        apple: `https://maps.apple.com/look-around?coordinate=${latitude},${longitude}`,
    };
}

export function streetMap(moveTo: (p: Pose) => void) {
    const map = document.querySelector<HTMLCanvasElement>('#map')!;
    const ctx = map.getContext('2d')!;
    const trip = document.querySelector('#trip')!;
    const streetView = document.querySelector<HTMLAnchorElement>('#street-view')!;
    const lookAround = document.querySelector<HTMLAnchorElement>('#look-around')!;
    const note = document.querySelector('#map-note')!;
    const hint = note.textContent;
    const select = document.querySelector<HTMLSelectElement>('#destinations')!;
    for (const { name } of starts) select.add(new Option(name, name));
    select.addEventListener('change', () => {
        const destination = starts.find(d => d.name === select.value);
        if (destination) moveTo(destination.pose);
        select.value = '';
    });
    let car: Car;
    let scale = 1, x = 0, y = 0;

    // Lift markers off the road so the street underneath remains selectable.
    const pin = (pose: Pose) => ({ x: pose.x, z: pose.z - 15 / scale });
    function draw(selected?: string) {
        const ratio = Math.min(devicePixelRatio, 2);
        const width = map.clientWidth, height = map.clientHeight;
        const top = width > 460 ? 104 : 76;
        // A pointerleave can arrive after selecting a destination has
        // closed the dialog. A hidden canvas has no drawable area.
        const span = Math.min((width - 36) / 3060, (height - top - 74) / 3310);
        if (span <= 0) return;
        scale = span;
        x = width / 2;
        y = (height + top - 74) / 2;
        map.width = width * ratio;
        map.height = height * ratio;
        ctx.scale(ratio, ratio);
        ctx.translate(x, y);
        ctx.scale(scale, scale);
        ctx.strokeStyle = '#ffffff0d';
        ctx.lineWidth = 1 / scale;
        ctx.beginPath();
        for (let d = -2500; d <= 2500; d += 250) {
            ctx.moveTo(d, -2000);
            ctx.lineTo(d, 2000);
            ctx.moveTo(-2500, d);
            ctx.lineTo(2500, d);
        }
        ctx.stroke();
        drawStreets(ctx, scale, width > 460 ? 3.6 : 2.8, selected);
        traceRoute(ctx, car, 3.5 / scale);
        labelRoads(ctx, scale);
        arrow(ctx, car, 19 / scale);
        for (const { name, pose, letter } of pins) {
            ctx.save();
            ctx.translate(pin(pose).x, pin(pose).z);
            ctx.scale(1 / scale, 1 / scale);
            ctx.beginPath();
            ctx.moveTo(-5, 6);
            ctx.lineTo(0, 15);
            ctx.lineTo(5, 6);
            ctx.arc(0, 0, 9, Math.PI / 4, Math.PI * 0.75, true);
            ctx.closePath();
            ctx.fillStyle = selected === name ? '#ee6215' : name === creekStart.name ? '#007476' : '#1565ab';
            ctx.strokeStyle = '#fff';
            ctx.lineWidth = 1.5;
            ctx.fill();
            ctx.stroke();
            ctx.font = '600 13px Barlow, sans-serif';
            ctx.fillStyle = '#fff';
            ctx.textAlign = 'center';
            ctx.fillText(letter, 0, 4.2);
            ctx.restore();
        }
        note.textContent = selected ?? hint;
    }
    function at(event: PointerEvent | MouseEvent) {
        const p = { x: (event.offsetX - x) / scale, z: (event.offsetY - y) / scale };
        for (const site of pins) if (distance(p, pin(site.pose)) * scale < 11) return site;
        const nearest = nearestRoad(p);
        if (nearest.distance * scale <= 15) return { name: nearest.road.name, pose: laneStart(nearest) };
    }
    map.addEventListener('pointermove', event => {
        const label = at(event)?.name;
        if ((label ?? hint) !== note.textContent) draw(label);
    });
    map.addEventListener('pointerleave', () => draw());
    map.addEventListener('click', event => {
        const point = at(event);
        if (point) moveTo(point.pose);
    });
    return (current: Car) => {
        car = current;
        const views = streetViews(car);
        streetView.href = views.google;
        lookAround.href = views.apple;
        trip.textContent = (current.trip / 1000).toFixed(2) + ' km';
        draw();
    };
}
