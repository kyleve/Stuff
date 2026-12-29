import { clamp, toScreen } from './projection.ts';
import { accessMark } from './access.ts';
import { places } from './surroundings.ts';
import { annotationOpacity, font, ink, type Box, type Frame, type Symbols } from './cartography.ts';
import type { Point } from './diagram.ts';
import { onDiagram, positionAt, type Position } from './landscape.ts';
import type { Network, Platform } from './network.ts';

const landmarks: Record<string, string> = {
    '127': 'Times Sq', '142': 'South Ferry', '701': 'Flushing', D43: 'Coney Island',
    '101': 'Van Cortlandt Park', F01: 'Jamaica-179 St', G05: 'Jamaica Center', '601': 'Pelham Bay Park',
    '120': '96 St', '116': '125 St', A24: 'Columbus Circle', A02: 'Inwood',
    H11: 'Far Rockaway', H15: 'Rockaway Park', R45: 'Bay Ridge', R01: 'Astoria',
    D17: 'Herald Sq', '631': 'Grand Central', '235': 'Atlantic Av', G08: 'Forest Hills',
};

// Favor the same side of the trunk up and down an avenue, including
// the abbreviated, multi-line names used at the closest interchanges.
const names: Record<string, string> = {
    A24: '59 St-Columbus|Circle', '124': '66 St-Lincoln|Center', A21: '81 St-Museum of Natural History',
    A27: '42 St-Port Authority|Bus Terminal', '127': 'Times Sq|42 St', '128': '34 St|Penn|Station',
    A28: '34 St|Penn|Station', '631': 'Grand Central|42 St', D16: '42 St|Bryant|Pk', D17: '34 St-Herald Sq',
    D15: '47-50 Sts|Rockefeller|Center', A32: 'W 4 St|Wash Sq', R20: '14 St-Union Sq',
    '640': 'Bklyn|Bridge|City|Hall', R24: 'City|Hall', '634': '23 St-Baruch College',
    D21: 'Broadway-Lafayette St', '635': '14 St-Union Sq', '126': '50|St',
    E01: 'World Trade|Center', A36: 'Chambers|St', '228': 'Park Pl', '639': 'Canal St', '630': '51 St', R11: 'Lexington Av/59 St', D14: '7 Av', B08: 'Lexington Av/63 St', '125': '59 St-Columbus|Circle',
    '628': '68 St|Hunter|College', '133': 'Christopher St-Stonewall', '142': 'South Ferry', '419': 'Wall|St',
    '724': '5 Av', R27: 'Whitehall St|South Ferry', '701': 'Flushing-Main St', '702': 'Mets-Willets Point',
    '706': '103 St-Corona Plaza', '716': '33 St|Rawson|St', '715': '40 St|Lowery|St', '714': '46 St|Bliss St', G21: 'Queens|Plaza', R21: '8 St|NYU', D43: 'Coney Island|Stillwell Av',
    G05: 'Jamaica Center-Parsons/Archer', A33: 'Spring|St', R22: 'Prince|St',
};
const right = new Set(('A14 A15 A16 A17 A18 A19 A20 A21 A22 A25 A30 ' +
    '128 621 622 623 624 625 626 627 628 629 630 631 632 633 634 635 636 637 638 ' +
    'R11 R14 R15 R16 R17 R18 R19 R20 R21 D15 D16 D17 D18 D19 D20 D21 D22 D24 M21').split(' '));

// Fixed type positions where several lines share the same short block.
// Coordinates mark the nearest edge of the text, not the symbol.
const callouts: Record<string, [number, number, CanvasTextAlign, number?]> = {
    '124': [59, 246, 'right'], '123': [59, 237, 'right'], A24: [75, 265.65, 'right'], '125': [75, 265.65, 'right'], '126': [96, 287, 'right'],
    '127': [105.4, 303.2, 'right'], A27: [75, 287, 'right'], '128': [119, 330, 'left'],
    A28: [75, 330, 'right'], D15: [163, 282.5, 'left'], D16: [163, 304.8, 'left'],
    R18: [177, 337.5, 'left'], D17: [163, 320, 'left'], '631': [207, 301, 'left'], '629': [193, 261.9, 'right'],
    R11: [211, 261.9, 'left'], R13: [176, 245, 'center'], R15: [135, 279, 'left'],
    R14: [135, 261.9, 'left'], F11: [211, 266, 'left'], B08: [181, 232, 'right'], '724': [176, 299.3, 'left'], '726': [45, 329, 'right'],
    D14: [110, 262, 'center'], D18: [145, 351, 'right'], '630': [211, 280.6, 'left'], F12: [191, 266, 'right'], B10: [159, 262, 'left'],
    '132': [119, 366, 'left'], R20: [207, 358, 'left'], D19: [145, 366, 'right'],
    A32: [133, 385, 'right', .88], D21: [211, 383.5, 'left'], '637': [207, 380, 'left'],
    A34: [133, 422, 'right'], R23: [172, 422, 'right'], A36: [133, 444, 'right', .8],
    '635': [207, 357.5, 'left'], R24: [173, 448, 'right'], '640': [193.4, 444.25, 'right', .91], M21: [227, 439, 'left'],
    '228': [150, 450, 'left'], E01: [150.6, 465.2, 'left'],
    R25: [173, 482, 'right'], M23: [217.9, 484, 'right'], '229': [235, 468, 'left'],
    R26: [173, 492, 'right'], R27: [179, 504.7, 'right', .875], '230': [235, 480, 'left'], '419': [193, 482.7, 'right'], '420': [203, 498, 'left'],
    D43: [486, 789, 'left'], D40: [548, 709, 'left'], G05: [611, 258, 'left'], R01: [305, 170, 'right'],
    '101': [65, 23, 'left'], '201': [275, 5, 'left'], '401': [175, 23, 'right'], '501': [309, 20, 'left'],
    '701': [473, 133, 'right'], '702': [462, 144, 'right'], '705': [451, 155, 'right'],
    '706': [440, 166, 'right'], '707': [429, 177, 'right'], '708': [428, 195, 'left'],
    '709': [417, 206, 'left'], '710': [391, 210, 'right'], '711': [384, 239, 'left'],
    '712': [363.5, 241.5, 'right', .73], '713': [368, 255, 'left'], '714': [347.5, 273, 'left'],
    '715': [340, 274.5, 'center', .83], '716': [327, 274.5, 'center', .83],
    G16: [365, 213, 'right'], G15: [367, 213, 'left'], G21: [318, 280.5, 'right', .94], G14: [396, 209, 'right'],
    '601': [384, 53, 'left'], '602': [377, 60, 'left'], '603': [370, 67, 'left'],
    '604': [363, 74, 'left'], '606': [356, 81, 'left'], '607': [349, 88, 'left'],
    '608': [342, 95, 'left'], '609': [335, 102, 'left'], '610': [328, 109, 'left'],
};

function outside(p: Point, frame: Frame) {
    return p.x < 0 || p.x > frame.width || p.y < 0 || p.y > frame.height;
}

function intersects(a: Box, b: Box) {
    return Math.abs(a.x - b.x) * 2 < a.w + b.w && Math.abs(a.y - b.y) * 2 < a.h + b.h;
}

// On the geographic map a row of train circles can run at any angle.
// Leave four pixels beyond its outer edge and keep the name clear of
// the zoom and expand buttons, including on a short landscape screen.
function calloutBoxes({ width, height }: Frame, point: Point, row: Box[], length: number): Box[] {
    const above = Math.min(point.y - 34, ...row.map(m => m.y - m.h / 2 - 20));
    const below = Math.max(point.y + 34, ...row.map(m => m.y + m.h / 2 + 20));
    const east = Math.max(point.x, ...row.map(m => m.x + m.w / 2)) + length / 2 + 4;
    const west = Math.min(point.x, ...row.map(m => m.x - m.w / 2)) - length / 2 - 4;
    const boxes: Box[] = [];
    const positions = [
        [point.x, above], [point.x, below], [east, point.y], [west, point.y],
        [east, above], [west, above], [east, below], [west, below],
        [point.x, above - 32], [point.x, below + 32],
    ];
    for (const [cx, y] of positions) {
        if (y < 20 || y > height - 20) continue;
        const left = y < 193 ? 60 : 5;
        const right = width - (y < 85 ? 60 : 5);
        const w = Math.min(right - left, length);
        const x = clamp(cx, left + w / 2, right - w / 2);
        const box = { x, y, w, h: 32 };
        if (!row.some(m => intersects(box, m))) boxes.push(box);
    }
    return boxes;
}

const placeColor = { borough: '#1c1b1a48', water: '#fff', park: '#a4ab76', beach: '#c99b57', rail: '#898989' };

function landmarksInView(ctx: CanvasRenderingContext2D, frame: Frame, pitch: number, reserve: (box: Box) => boolean) {
    for (const { text, type, position, angle, bearing } of places) {
        if (frame.network.historical && type === 'rail') continue;
        if (type !== 'borough' && pitch < 7) continue;
        const p = toScreen(positionAt(position, frame.mix), frame);
        if (outside(p, frame)) continue;
        const size = type === 'borough' ? Math.min(54, Math.max(12, pitch * 3))
            : type === 'water' ? Math.min(24, pitch * 1.08) : Math.min(18, Math.max(9, pitch * .68));
        const radians = (angle * (1 - frame.mix) + bearing * frame.mix) * Math.PI / 180;
        const cos = Math.abs(Math.cos(radians)), sin = Math.abs(Math.sin(radians));
        ctx.font = (type === 'rail' ? '400' : '700') + ' 20px ' + font;
        const parts = text.split('|');
        const w = Math.max(...parts.map(part => ctx.measureText(part).width)) * size / 20;
        const h = parts.length * size;
        if (!reserve({ ...p, w: w * cos + h * sin, h: h * cos + w * sin })) continue;
        ctx.save();
        ctx.translate(p.x, p.y);
        ctx.rotate(radians);
        ctx.scale(size / 20, size / 20);
        ctx.textAlign = 'center';
        ctx.textBaseline = 'middle';
        ctx.fillStyle = placeColor[type];
        parts.forEach((part, i) => ctx.fillText(part, 0, (i - (parts.length - 1) / 2) * 21));
        ctx.restore();
    }
}

function accessibility(ctx: CanvasRenderingContext2D, box: Box, note: string, active: boolean) {
    ctx.save();
    ctx.translate(box.x - box.w / 2, box.y);
    ctx.fillStyle = active ? '#0075bd' : '#757575';
    if (note) {
        ctx.textAlign = 'left';
        ctx.fillText(note, 0, box.h * .34);
        ctx.translate(box.w - box.h, 0);
    }
    ctx.scale(box.h / 32, box.h / 32);
    ctx.translate(0, -16);
    ctx.beginPath();
    ctx.roundRect(0, 0, 32, 32, 4);
    ctx.fill();
    ctx.fillStyle = ctx.strokeStyle = '#fff';
    ctx.lineCap = ctx.lineJoin = 'round';
    ctx.lineWidth = 3;
    ctx.beginPath();
    ctx.arc(13, 5.5, 3, 0, Math.PI * 2);
    ctx.fill();
    ctx.beginPath();
    ctx.arc(12, 20, 8, .32, 4.36);
    ctx.moveTo(13, 10);
    ctx.lineTo(14, 17);
    ctx.lineTo(22, 17);
    ctx.lineTo(26, 25);
    ctx.lineTo(29, 24);
    ctx.moveTo(14, 12);
    ctx.lineTo(20, 12);
    ctx.stroke();
    ctx.restore();
}

// Reserve a coarse screen grid for tracks and transfers. Sampling the
// geometry keeps labels off the ribbons without reading canvas pixels.
function grid(frame: Frame, network: Network, pitch: number, screen: (p: Position) => Point) {
    const unit = 2;
    const cols = Math.ceil(frame.width / unit), rows = Math.ceil(frame.height / unit);
    const blocked = new Uint8Array(cols * rows);
    function segment(a: Point, b: Point) {
        if (Math.max(a.x, b.x) < 0 || Math.max(a.y, b.y) < 0 ||
            Math.min(a.x, b.x) > frame.width || Math.min(a.y, b.y) > frame.height) return;
        const length = Math.max(Math.abs(b.x - a.x), Math.abs(b.y - a.y));
        const steps = Math.ceil(length / unit) || 1;
        for (let i = 0; i <= steps; i++) {
            const x = Math.floor((a.x + (b.x - a.x) * i / steps) / unit);
            const y = Math.floor((a.y + (b.y - a.y) * i / steps) / unit);
            if (x >= 0 && x < cols && y >= 0 && y < rows) blocked[y * cols + x] = 1;
        }
    }
    for (const track of network.tracks) {
        let prior = screen(track.path[0]);
        for (let i = 1; i < track.path.length; i++) {
            const point = screen(track.path[i]);
            segment(prior, point);
            prior = point;
        }
    }
    for (const { links } of network.groups) for (const { a, b } of links) segment(screen(a), screen(b));
    return ({ x, y, w, h }: Box) => {
        const clearance = Math.max(1, pitch * .43);
        const u = w / 2 + clearance, v = h / 2 + clearance;
        for (let j = Math.max(0, Math.floor((y - v) / unit)); j <= Math.min(rows - 1, (y + v) / unit); j++) {
            for (let i = Math.max(0, Math.floor((x - u) / unit)); i <= Math.min(cols - 1, (x + u) / unit); i++) {
                if (blocked[j * cols + i]) return true;
            }
        }
        return false;
    };
}

export function captions(ctx: CanvasRenderingContext2D) {
    const widths = new Map<string, number>();
    function measure(text: string) {
        if (!widths.has(text)) widths.set(text, ctx.measureText(text).width);
        return widths.get(text)!;
    }
    return (frame: Frame, { pitch, rows, hits, reserved, marks, highlightDiameter }: Symbols, corner: number) => {
        const { mix, width, height, selected, hover, matches, network } = frame;
        const terminals = new Set(network.bullets.map(bullet => bullet.stop));
        const screen = (p: Position) => toScreen(positionAt(p, mix), frame);
        const opacity = annotationOpacity(mix);
        if (!opacity) return hits;
        ctx.save();
        ctx.globalAlpha = opacity;
        ctx.textBaseline = 'alphabetic';
        const buttons = { x: width - corner / 2, y: 30, w: corner, h: 60 };
        const occupied: Box[] = [...reserved, { x: 30, y: 93, w: 60, h: 186 }, buttons];
        // Keep the selected name in the same place when the pointer
        // enlarges a neighboring train. Place the hover label last.
        const highlight = (stop: Platform) => marks.filter(m => m.stop === stop)
            .map(m => ({ x: m.x, y: m.y, w: highlightDiameter, h: highlightDiameter }));
        const selection = selected ? highlight(selected) : [];
        occupied.push(...selection);
        const card = pitch < 6.5 || (mix > .5 || network.historical) && matches.size < 20 ? selected : undefined;
        function callout(stop: Platform) {
            const point = screen(stop);
            if (outside(point, frame)) return false;
            const name = stop.station.name;
            ctx.font = '700 14px ' + font;
            const row = stop === selected ? selection : highlight(stop);
            const options = calloutBoxes(frame, point, row, ctx.measureText(name).width + 22);
            const clear = options.find(b => !marks.some(m => intersects(b, m)) && !occupied.some(o => intersects(b, o)));
            const box = clear ?? (pitch < 6.5 ? options.find(b => !intersects(b, buttons)) : undefined);
            if (!box) return false;
            const { x, y, w } = box;
            occupied.push(box);
            hits.push({ ...box, stop });
            ctx.fillStyle = ink;
            ctx.beginPath();
            ctx.roundRect(x - w / 2, y - 16, w, 32, 4);
            ctx.fill();
            ctx.textAlign = 'center';
            ctx.fillStyle = '#fff';
            ctx.fillText(name, x, y + 5, w - 16);
            return true;
        }
        const identifier = ({ station }: Platform) => station.complex + '/' + station.name;
        const named = new Set<string>();
        if (card && callout(card)) named.add(identifier(card));
        const blocked = grid(frame, network, pitch, screen);
        // A ribbon whose centerline falls just outside the grid can
        // still cover the outer half of a lane along the canvas edge.
        const inset = Math.max(2, pitch / 2);
        const fits = (box: Box, fixed: boolean) => box.x - box.w / 2 > inset && box.x + box.w / 2 < width - inset &&
            box.y - box.h / 2 > inset && box.y + box.h / 2 < height - inset &&
            !occupied.some(b => intersects(box, b)) && (fixed || !blocked(box));
        // At city scale leave room for the boroughs before filling in
        // individual streets. At neighborhood scale the streets win.
        const overview = pitch < 4;
        const labelPlaces = () => landmarksInView(ctx, frame, pitch, box => {
            if (!fits(box, false)) return false;
            occupied.push(box);
            return true;
        });
        if (overview) labelPlaces();
        const score = (p: Platform) => (selected === p ? 64 : 0) + (matches.has(p.station.gtfs) ? 32 : 0) +
            (overview && terminals.has(p) ? 6 : 0) +
            (callouts[p.station.gtfs] ? 6 : 0) + (landmarks[p.station.gtfs] ? 4 : 0) + (p.covered ? 2 : 0) + (names[p.station.gtfs] ? 1 : 0);
        rows.sort((a, b) => score(b) - score(a));
        const access: { box: Box; align: string; note: string; stop: Platform }[] = [];
        const size = Math.min(25, Math.max(9.5, pitch * .925));
        const line = size * 1.035;
        ctx.font = '100px ' + font;
        for (const p of rows) {
            const { gtfs, name } = p.station;
            const active = matches.has(gtfs);
            if (named.has(identifier(p))) continue;
            const terminal = overview && terminals.has(p);
            if (overview && !landmarks[gtfs] && !terminal && (!active || frame.scale < 1.25 && matches.size > 32)) continue;
            const label = (pitch < 7 && landmarks[gtfs]) || names[gtfs] || name.replace(/-(?=[A-Z])/, '|');
            const parts = label.split('|');
            const note = callouts[gtfs];
            const fixed = note && !network.historical && mix === 0 && pitch >= 10;
            const stretch = fixed ? note[3] ?? 1 : 1;
            const w = Math.max(...parts.map(measure)) * size * stretch / 100 + 2;
            const h = parts.length * line + (overview ? 1.5 : 0);
            const a = screen(p);
            const points = network.historical ? [a] : Object.values(p.tracks).map(screen);
            const x = points.map(q => q.x), y = points.map(q => q.y);
            const pad = pitch / 2 + (p === selected ? pitch * .4 + 3 : 3);
            const west = { x: Math.min(...x) - pad - w / 2, y: a.y, align: 'right' },
                east = { x: Math.max(...x) + pad + w / 2, y: a.y, align: 'left' };
            const options = right.has(gtfs) ? [east, west] : [west, east];
            options.push({ x: a.x, y: Math.min(...y) - pad - h / 2, align: 'center' },
                { x: a.x, y: Math.max(...y) + pad + h / 2, align: 'center' });
            if (mix > .5 || pitch > 7 || terminal) {
                // On slanting or tightly spaced tracks the nearest edge of
                // the text can clip a stroke. Try a slightly wider gutter.
                const gap = Math.min(24, h * .7 + 2);
                options.push({ ...west, x: west.x - gap }, { ...east, x: east.x + gap });
                if (mix > .5 || terminal) {
                    for (const direction of [-1, 1]) {
                        const y = a.y + direction * (h / 2 + pad);
                        options.push({ ...west, y }, { ...east, y });
                    }
                }
            }
            if (fixed) {
                const [x, y, align] = note;
                const loc = toScreen(onDiagram(x, y), frame);
                const offset = align === 'left' ? w / 2 : align === 'right' ? -w / 2 : 0;
                options.unshift({ x: loc.x + offset, y: loc.y, align });
            }
            for (const pos of options) {
                const box = { ...pos, w, h };
                if (!fits(box, !!fixed && pos === options[0])) continue;
                named.add(identifier(p));
                occupied.push(overview ? { ...box, w: w + 10, h: h + 1 } : box);
                if (active) hits.push({ ...box, stop: p });
                const mark = !network.historical && pitch >= 9 ? accessMark(gtfs) : undefined;
                if (mark) access.push({ box, align: pos.align, note: mark.note, stop: network.platforms.get(mark.platform)! });
                ctx.save();
                ctx.globalAlpha *= frame.opacity?.platforms.get(p) ?? 1;
                ctx.translate(pos.x, pos.y);
                ctx.scale(size * stretch / 100, size / 100);
                ctx.textAlign = pos.align as CanvasTextAlign;
                ctx.fillStyle = active ? ink : '#666';
                const offset = pos.align === 'center' ? 0 : (pos.align === 'left' ? -1 : 1) * (w / 2 - 1);
                parts.forEach((text, i) => ctx.fillText(text, offset * 100 / (size * stretch), (i - (parts.length - 1) / 2) * 103.5 + 35));
                ctx.restore();
                break;
            }
        }
        // Place these last. A pictogram can move below a name or disappear
        // at a crowded interchange, but should never displace another name.
        const icon = Math.max(10, Math.round(size * .9));
        ctx.font = '700 ' + icon + 'px ' + font;
        for (const { box, align, note, stop } of access) {
            const w = icon + (note ? ctx.measureText(note).width + 3 : 0);
            const side = align === 'right' ? -1 : align === 'left' ? 1 : 0;
            const below = { x: box.x - side * (box.w - w) / 2, y: box.y + (box.h + icon) / 2 + 1 };
            const beside = { x: box.x + (box.w + w) / 2 + 2, y: box.y + (box.h - line) / 2 };
            for (const p of note || side < 0 ? [below] : [beside, below]) {
                const badge = { ...p, w, h: icon };
                if (!fits(badge, false)) continue;
                occupied.push(badge);
                const active = matches.has(stop.station.gtfs);
                if (active) hits.push({ ...badge, stop });
                accessibility(ctx, badge, note, active);
                break;
            }
        }
        if (!overview) labelPlaces();
        // A callout must not move the label that the pointer just entered.
        if (hover && !named.has(identifier(hover))) callout(hover);
        ctx.restore();
        return hits;
    };
}
