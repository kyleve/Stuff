// One car for each period, not a claim about the fleet at a particular
// station. The World’s Fair and Redbird entries show two liveries of one
// type. See the station guide for diagrams, photographs and service dates.
const fleet = [
    { year: 1904, name: 'Gibbs Hi-V', number: 3352, width: 128, paint: '#a2331d' },
    { year: 1910, name: 'Hedley Hi-V', number: 3700, width: 128, paint: '#455935' },
    { year: 1915, name: 'BMT Standard', number: 2000, width: 152, paint: '#ae6527' },
    { year: 1932, name: 'R1', number: 100, width: 144, paint: '#405c33' },
    { year: 1948, name: 'R10', number: 3184, width: 144, paint: '#f1f3ed' },
    { year: 1963, name: 'World’s Fair R33', number: 9306, width: 128, paint: '#1bb4c9' },
    { year: 1975, name: 'R46', number: 500, width: 168, paint: 'url(#steel)' },
    { year: 1984, name: 'Redbird', number: 9327, width: 128, paint: '#d5221a' },
    { year: 2000, name: 'R142', number: 6301, width: 128, paint: 'url(#steel)' },
    { year: 2006, name: 'R160', number: 8713, width: 144, paint: 'url(#steel)' },
    { year: 2023, name: 'R211', number: 4060, width: 144, paint: 'url(#steel)' },
] as const;

type Car = (typeof fleet)[number];

export function carAt(year: number) {
    return fleet.findLast(car => car.year <= year) ?? fleet[0];
}

// Design in pixels at the actual 32 px desktop height. Each width is
// a multiple of eight, so the 24 px phone version is also an even width.
// Rectangles keep sharp sashes and stripes. The roof and wheels retain
// their curves at the native resolution of the display.
function plate(x: number, y: number, w: number, h: number, fill: string) {
    return `<rect x="${x}" y="${y}" width="${w}" height="${h}" fill="${fill}" shape-rendering="crispEdges"/>`;
}

function repeat(n: number, shape: (i: number) => string) {
    return Array.from({ length: n }, (_, i) => shape(i)).join('');
}

const ink = '#070b0e';
const trim = '#a9b6bd';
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
    if (!frame) return pane + plate(x + 1, 7, width - 2, 3, '#557c93');
    const light = frame === trim ? '#78a0b4' : '#dfa957';
    return plate(x - 1, 5, width + 2, 11, frame) + pane +
        plate(x + 1, 7, width - 2, 2, light) + plate(x, 9, width, 1, frame) +
        plate(x + 1, 10, width - 2, 1, '#274151');
}

function interborough({ year, width: w }: Car) {
    // The Hedley car traded a pair of windows for a center door.
    const frame = year === 1904 ? '#ffca59' : '#ebca80';
    const windows = repeat(7, i => {
        const x = 13 + i * 15;
        if (year === 1910 && i === 3) return '';
        return glass(x, 5, frame) + glass(x + 6, 5, frame);
    });
    const door = (x: number) => plate(x, 5, 9, 20, '#0005') + glass(x + 1, 7) + plate(x + 1, 17, 7, 5, '#fff2');
    return plate(12, 16, w - 24, 1, frame) + plate(12, 22, w - 24, 1, frame) +
        windows + door(2) + door(w - 11) + (year === 1910 ? door(59) :
            `<text x="64" y="21" font-size="4" letter-spacing=".7" text-anchor="middle" fill="${frame}">INTERBOROUGH</text>`);
}

function livery({ year, width: w }: Car) {
    if (year === 1948) {
        return plate(1, 4, w - 2, 1, '#ff6300') + plate(1, 18, w - 2, 6, '#252f38') +
            plate(1, 17, w - 2, 2, '#ff6300');
    }
    if (year === 1963) {
        return `<rect x="9" y="4" width="${w - 18}" height="14" fill="#002844" rx="7"/>
            <rect x="10" y="5" width="${w - 20}" height="12" fill="white" rx="6"/>` +
            plate(1, 19, w - 2, 1, '#fff');
    }
    if (year === 1975) {
        return plate(1, 16, w - 2, 5, '#013da9') + plate(1, 22, w - 2, 1, '#66717b');
    }
    if (year === 2000) return plate(1, 4, 2, 20, '#dc1324');
    if (year === 2023) {
        return `<path d="M3 24 13 4h32L35 24Z" fill="#00235c"/>
            <path d="M5 24 15 4" stroke="#ffcd0d" stroke-width="2"/>
            <path d="M7 24 17 4" stroke="#fff"/>`;
    }
    return '';
}

function doubleDoors(car: Car) {
    const { year, width: w } = car;
    const modern = year >= 2000;
    const count = year === 1915 || w === 128 ? 3 : 4;
    const inset = year === 1915 || year === 2023 ? 24 : 18;
    const pitch = (w - 2 * inset) / (count - 1);
    const frame = modern ? undefined : year <= 1932 ? '#d3ad72' : trim;
    const door = year === 2023 ? 15 : 13;
    const banks = repeat(count, i => {
        const center = inset + i * pitch, x = center - Math.floor(door / 2);
        const color = year === 2023 && !i ? '#003578' : year === 1963 ? '#fff' : car.paint;
        const opening = plate(x, 5, door, 20, ink) + plate(x + 1, 6, door - 2, 18, color) +
            (year === 1963 ? plate(x + 1, 17, door - 2, 7, car.paint) : '') +
            (year === 1948 ? plate(x + 1, 18, door - 2, 6, '#252f38') + plate(x + 1, 17, door - 2, 2, '#ff6300') : '') +
            plate(x + 1, 6, 1, 17, '#ffffff2b') + plate(center, 6, 1, 18, ink) +
            glass(x + 2, center - x - 3) + glass(center + 2, center - x - 3);
        if (i === count - 1) return opening;
        const middle = center + pitch / 2;
        if (modern) {
            const window = glass(middle - 6, 13);
            const sign = plate(middle - 6, 5, 13, 4, ink) + plate(middle - 5, 6, 9, 1, '#ffb300');
            return opening + window + (i === 0 ? sign : '');
        }
        const [panes, width] = year === 1915 ? [4, 7] : year === 1932 ? [3, 5] : year === 1948 ? [2, 9]
            : year === 1975 ? [2, 12] : [4, 6];
        const first = middle + 1 - (width + 1) * panes / 2;
        const windows = repeat(panes, j => glass(first + j * (width + 1), width, frame));
        return opening + windows;
    });
    const flag = modern ? plate(w - 11, 16, 9, 5, '#fff') +
        repeat(3, i => plate(w - 11, 16 + i * 2, 9, 1, '#cd1431')) + plate(w - 11, 16, 4, 3, '#003986') : '';
    return glass(4, 6, frame) + glass(w - 10, 6, frame) + banks + flag;
}

function roof({ year, width: w }: Car) {
    const color = year <= 1932 ? '#16181a' : year === 1963 ? '#127788' : '#999fa3';
    const top = `<path d="M.5 3.5Q1 1 6 1H${w - 6}Q${w - 1} 1 ${w - .5} 3.5Z" fill="${color}" stroke="${ink}"/>`;
    if (year <= 1932) {
        return top + plate(9, 0, w - 18, 3, ink) +
            repeat(13, i => plate(11 + i * Math.floor((w - 19) / 13), 1, 5, 1, '#f1d69d'));
    }
    if (year < 1984) return top + repeat(10, i => plate(9 + i * Math.floor((w - 12) / 10), 2, 6, 2, ink));
    return top + plate(23, 0, w - 46, 3, '#383d42') + plate(30, 0, 20, 2, '#a4abae') + plate(w - 50, 0, 20, 2, '#a4abae');
}

export function carGraphic(car: Car) {
    const { year, width: w, paint, number } = car;
    return `<svg xmlns="http://www.w3.org/2000/svg" width="${w}" height="32" viewBox="0 0 ${w} 32"
        font-family="Helvetica,Arial,sans-serif" font-weight="bold">
        <defs>${steel}</defs>
        ${plate(33, 26, w - 66, 3, ink)}${truck(18)}${truck(w - 18)}
        ${plate(0, 3, w, 23, ink)}${plate(1, 4, w - 2, 20, paint)}${roof(car)}
        ${livery(car)}${year < 1915 ? interborough(car) : doubleDoors(car)}
        ${plate(1, 4, w - 2, 1, '#ffffff3b')}${plate(1, 23, w - 2, 1, '#0004')}
        ${year >= 1948 ? plate(1, 17, 11, 5, ink) : ''}
        <text x="2" y="21" font-size="4" fill="${year < 1948 ? '#ffe9a0' : '#fff'}">${number}</text>
    </svg>`;
}
