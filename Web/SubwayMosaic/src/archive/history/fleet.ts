// One car for each period, not a claim about the fleet at a particular
// station. The World’s Fair and Redbird entries show two liveries of one
// type. See the station guide for diagrams, photographs and service dates.
type Doors = {
    pairs: 3 | 4;
    inset: number;
    spacing?: number;
    windows: 'sealed' | readonly [panes: number, width: number];
};

interface Car {
    year: number;
    name: string;
    number: number;
    width: number;
    paint: string;
    roof: 'clerestory' | 'vents' | 'AC' | 'smooth';
    livery: 'plain' | 'orange' | 'bluebird' | 'slant' | 'fluted' | 'red-end' | 'wave';
    handrail?: 'low' | 'high';
    doors: 'gibbs' | 'hedley' | Doors;
}

const redbird: Doors = { pairs: 3, inset: 18, windows: [4, 6] };
const stainless = 'url(#steel)';
const slant = {
    name: 'R40 Slant', number: 4248, width: 144, paint: stainless,
    roof: 'smooth', livery: 'slant', doors: { pairs: 4, inset: 18, spacing: 32, windows: [1, 13] },
} as const;
const fleet: Car[] = [
    { year: 1904, name: 'Gibbs Hi-V', number: 3352, width: 128, paint: '#a2331d',
        roof: 'clerestory', livery: 'plain', doors: 'gibbs' },
    { year: 1910, name: 'Hedley Hi-V', number: 3700, width: 128, paint: '#455935',
        roof: 'clerestory', livery: 'plain', doors: 'hedley' },
    { year: 1915, name: 'BMT Standard', number: 2000, width: 152, paint: '#ae6527',
        roof: 'clerestory', livery: 'plain', doors: { pairs: 3, inset: 24, windows: [4, 7] } },
    { year: 1932, name: 'R1', number: 100, width: 144, paint: '#405c33',
        roof: 'clerestory', livery: 'plain', doors: { pairs: 4, inset: 18, windows: [3, 5] } },
    { year: 1948, name: 'R10', number: 3184, width: 144, paint: '#f1f3ed',
        roof: 'vents', livery: 'orange', doors: { pairs: 4, inset: 18, windows: [2, 9] } },
    { year: 1963, name: 'World’s Fair R33', number: 9306, width: 128, paint: '#1bb4c9',
        roof: 'vents', livery: 'bluebird', doors: redbird },
    // The slanted ends survived the addition of taller handholds.
    // https://www.nycsubway.org/perl/show?5193 and /perl/show?87197
    { ...slant, year: 1968, handrail: 'low' },
    { ...slant, year: 1969, handrail: 'high' },
    // The single-unit World's Fair R33s kept their fans through their
    // Redbird years. https://collections.trolleymuseum.org/items/287
    { year: 1984, name: 'Redbird', number: 9327, width: 128, paint: '#d5221a',
        roof: 'vents', livery: 'plain', doors: redbird },
    // Represent the R46 after overhaul and renumbering, with bare steel
    // between two groups of ribs. https://www.nycsubway.org/perl/show?133068
    { year: 1995, name: 'R46', number: 6244, width: 168, paint: stainless,
        roof: 'smooth', livery: 'fluted', doors: { pairs: 4, inset: 18, spacing: 42, windows: [1, 15] } },
    { year: 2000, name: 'R142', number: 6301, width: 128, paint: stainless,
        roof: 'AC', livery: 'red-end', doors: { pairs: 3, inset: 18, windows: 'sealed' } },
    { year: 2006, name: 'R160', number: 8713, width: 144, paint: stainless,
        roof: 'AC', livery: 'plain', doors: { pairs: 4, inset: 18, windows: 'sealed' } },
    { year: 2023, name: 'R211', number: 4060, width: 144, paint: stainless,
        roof: 'AC', livery: 'wave', doors: { pairs: 4, inset: 24, windows: 'sealed' } },
];

export function carAt(year: number) {
    return fleet.findLast(car => car.year <= year) ?? fleet[0];
}

// Design in pixels at the actual 32 px desktop height. Each width is
// a multiple of eight, so the 24 px phone version is also an even width.
// Rectangles keep sharp sashes and stripes. The roof and wheels retain
// their curves at the native resolution of the display.
function rect(x: number, y: number, w: number, h: number, fill: string) {
    return `<rect x="${x}" y="${y}" width="${w}" height="${h}" fill="${fill}" shape-rendering="crispEdges"/>`;
}

function repeat(n: number, shape: (i: number) => string) {
    return Array.from({ length: n }, (_, i) => shape(i)).join('');
}

const ink = '#070b0e';
const trim = '#95a1a6';
const steel = `<linearGradient id="steel" x2="0" y2="1">
    <stop stop-color="#fff"/><stop offset=".27" stop-color="#b7c3ce"/>
    <stop offset=".52" stop-color="#fff"/><stop offset=".72" stop-color="#dfe6e9"/>
    <stop offset="1" stop-color="#87939e"/></linearGradient>`;

function truck(x: number) {
    return `<g transform="translate(${x} 29)">
        <path d="M-12-4H12L9 0H-9Z" fill="#21262a"/>
        <path d="M-9-2H9V-1H-9Z" fill="#8e999e"/>
        ${[-7, 7].map(cx => `<circle cx="${cx}" r="3"/><circle cx="${cx}" r="1.5" fill="#b7c2c6"/>`).join('')}
    </g>`;
}

function glass(x: number, width: number, frame?: string) {
    const pane = `<rect x="${x}" y="6" width="${width}" height="9" rx="1" fill="#030c15"/>`;
    if (!frame) return pane + rect(x + 1, 7, width - 2, 3, '#557c93');
    const light = frame === trim ? '#78a0b4' : '#dfa957';
    return rect(x - 1, 5, width + 2, 11, frame + 'bf') + pane +
        rect(x + 1, 7, width - 2, 2, light) + rect(x, 9, width, 1, frame) +
        rect(x + 1, 10, width - 2, 1, '#274151');
}

function interborough({ doors, width: w }: Car) {
    // The Hedley car traded a pair of windows for a center door.
    const frame = doors === 'gibbs' ? '#ffca59' : '#ebca80';
    const windows = repeat(7, i => {
        const x = 13 + i * 15;
        if (doors === 'hedley' && i === 3) return '';
        return glass(x, 5, frame) + glass(x + 6, 5, frame);
    });
    const door = (x: number) => rect(x, 5, 9, 20, '#0005') + glass(x + 1, 7) + rect(x + 1, 17, 7, 5, '#fff2');
    return rect(12, 16, w - 24, 1, frame) + rect(12, 22, w - 24, 1, frame) +
        windows + door(2) + door(w - 11) + (doors === 'hedley' ? door(59) :
            `<text x="64" y="21" font-size="4" letter-spacing=".7" text-anchor="middle" fill="${frame}">INTERBOROUGH</text>`);
}

function stripes({ livery, width: w }: Car) {
    if (livery === 'orange') {
        return rect(1, 4, w - 2, 1, '#ff6300') + rect(1, 18, w - 2, 6, '#252f38') +
            rect(1, 17, w - 2, 2, '#ff6300');
    }
    if (livery === 'bluebird') {
        return `<rect x="9" y="4" width="${w - 18}" height="14" fill="#002844" rx="7"/>
            <rect x="10" y="5" width="${w - 20}" height="12" fill="white" rx="6"/>` +
            rect(1, 19, w - 2, 1, '#fff');
    }
    if (livery === 'fluted') {
        return repeat(2, i => rect(1, 16 + 5 * i, w - 2, 1, '#78858f') +
            rect(1, 17 + 5 * i, w - 2, 1, '#f4f7f9') + rect(1, 18 + 5 * i, w - 2, 1, '#919da4'));
    }
    if (livery === 'slant') {
        return rect(1, 16, w - 2, 8, '#737e8c') + rect(1, 23, w - 2, 1, '#c5ced9');
    }
    if (livery === 'red-end') return rect(1, 4, 2, 20, '#dc1324');
    if (livery === 'wave') {
        return `<path d="M3 24 13 4h32L35 24Z" fill="#00235c"/>
            <path d="M5 24 15 4" stroke="#ffcd0d" stroke-width="2"/>
            <path d="M7 24 17 4" stroke="#fff"/>`;
    }
    return '';
}

function doubleDoors(car: Car, doors: Doors) {
    const { pairs, inset, windows } = doors;
    const { width: w, livery } = car;
    const modern = windows === 'sealed';
    const pitch = doors.spacing ?? (w - 2 * inset) / (pairs - 1);
    const frame = modern ? undefined : car.roof === 'clerestory' ? '#d3ad72' : trim;
    const door = livery === 'wave' ? 15 : 13;
    const banks = repeat(pairs, i => {
        const center = inset + i * pitch, x = center - Math.floor(door / 2);
        const color = livery === 'wave' && !i ? '#003578' : livery === 'bluebird' ? '#fff' : car.paint;
        const opening = rect(x, 5, door, 20, '#08141e55') + rect(x + 1, 6, door - 2, 18, color) +
            (livery === 'bluebird' ? rect(x + 1, 17, door - 2, 7, car.paint) : '') +
            (livery === 'orange' ? rect(x + 1, 18, door - 2, 6, '#252f38') + rect(x + 1, 17, door - 2, 2, '#ff6300') : '') +
            (livery === 'slant' ? rect(x + 1, 16, door - 2, 8, '#697586') : '') +
            rect(x + 1, 6, 1, 17, '#ffffff40') + rect(center, 6, 1, 18, '#0b151ea6') +
            glass(x + 2, center - x - 3) + glass(center + 2, center - x - 3);
        if (i === pairs - 1) return opening;
        const middle = center + pitch / 2;
        if (modern) {
            const window = glass(middle - 6, 13);
            const sign = rect(middle - 6, 5, 13, 4, ink) + rect(middle - 5, 6, 9, 1, '#ffb300');
            return opening + window + (i === 0 ? sign : '');
        }
        const [panes, width] = windows;
        const first = middle + 1 - (width + 1) * panes / 2;
        const sign = i === 1 && livery === 'slant'
            ? rect(first, 6, width, 4, ink) + rect(middle - 1, 6, 3, 4, '#c12c6a') : '';
        return opening + repeat(panes, j => glass(first + j * (width + 1), width, frame)) + sign;
    });
    const flag = (x: number, y: number) => rect(x, y, 9, 5, '#fff') +
        repeat(3, i => rect(x, y + i * 2, 9, 1, '#cd1431')) + rect(x, y, 4, 3, '#003986');
    if (livery === 'fluted') {
        return banks + flag(2, 11) + glass(w - 8, 5) +
            '<circle cx="155" cy="10" r="3.5" fill="#f9fbfb" stroke="#8b9295"/><circle cx="154.5" cy="10" r="2" fill="#426390"/>';
    }
    if (livery === 'slant') {
        return banks + rect(131, 4, 12, 20, '#c5cbd1') + glass(132, 5) +
            '<path d="M137 4 143 24" stroke="#454b52"/><circle cx="125.5" cy="10" r="4" fill="#bec6cb"/>' +
            '<path d="M122.5 8h6m-3 0-2 4" stroke="#233e66"/><path d="M125 12l1-2h1l-1 2h2" stroke="#de5725" fill="none"/>';
    }
    return glass(4, 6, frame) + glass(w - 10, 6, frame) + banks + (modern ? flag(w - 11, 16) : '');
}

function roof({ roof, livery, width: w }: Car) {
    const color = roof === 'clerestory' ? '#16181a' : livery === 'bluebird' ? '#127788' : '#999fa3';
    const top = `<path d="M.5 3.5Q1 1 6 1H${w - 6}Q${w - 1} 1 ${w - .5} 3.5Z" fill="${color}" stroke="#3b4144"/>`;
    if (roof === 'clerestory') {
        return top + rect(9, 0, w - 18, 3, '#292a29') +
            repeat(13, i => rect(11 + i * Math.floor((w - 19) / 13), 1, 5, 1, '#f1d69d'));
    }
    if (roof === 'vents') return top + repeat(10, i => rect(9 + i * Math.floor((w - 12) / 10), 2, 6, 2, ink));
    if (roof === 'smooth') return top + rect(6, 2, w - 12, 1, '#d9dfe4');
    return top + rect(23, 0, w - 46, 3, '#383d42') + rect(30, 0, 20, 2, '#a4abae') + rect(w - 50, 0, 20, 2, '#a4abae');
}

export function carGraphic(car: Car) {
    const { doors, width: w, paint, number, livery } = car;
    const numberPlate = car.roof !== 'clerestory';
    const highPlate = livery === 'fluted' || livery === 'slant';
    const plateY = highPlate ? 5 : 17;
    const angled = livery === 'slant';
    return `<svg xmlns="http://www.w3.org/2000/svg" width="${w}" height="32" viewBox="0 0 ${w} 32"
        font-family="Helvetica,Arial,sans-serif" font-weight="bold">
        <defs>${steel}${angled ? '<clipPath id="cab"><path d="M0 0H136L144 25H0Z"/></clipPath>' : ''}</defs>
        ${rect(33, 25, w - 66, 3, '#24282b')}${truck(18)}${truck(w - 18)}
        <g${angled ? ' clip-path="url(#cab)"' : ''}>
        ${rect(0, 3, w, 22, '#313537')}${rect(1, 4, w - 2, 20, paint)}${roof(car)}
        ${stripes(car)}${typeof doors === 'string' ? interborough(car) : doubleDoors(car, doors)}
        ${rect(1, 4, w - 2, 1, '#ffffff3b')}${rect(1, 23, w - 2, 1, '#0003')}
        </g>
        ${car.handrail === 'high' ? '<path d="M140 12 143 10V24M141 18H143" fill="none" stroke="#47515b"/>' : ''}
        ${car.handrail === 'low' ? '<path d="M141 16H143V24" fill="none" stroke="#69737b"/>' : ''}
        ${numberPlate ? rect(1, plateY, 11, 5, '#21262a') : ''}
        <text x="2" y="${plateY + 4}" font-size="4" fill="${numberPlate ? '#fff' : '#ffe9a0'}">${number}</text>
    </svg>`;
}
