// One car for each period, not a claim about the fleet at a particular
// station. The World’s Fair and Redbird entries show two liveries of one
// type. See the station guide for diagrams, photographs and service dates.
const fleet = [
    { year: 1904, name: 'Gibbs Hi-V', number: 3352, width: 222, paint: '#a2331d' },
    { year: 1910, name: 'Hedley Hi-V', number: 3700, width: 222, paint: '#455935' },
    { year: 1915, name: 'BMT Standard', number: 2000, width: 264, paint: '#ae6527' },
    { year: 1932, name: 'R1', number: 100, width: 248, paint: '#405c33' },
    { year: 1948, name: 'R10', number: 3184, width: 248, paint: '#f1f3ed' },
    { year: 1963, name: 'World’s Fair R33', number: 9306, width: 222, paint: '#1bb4c9' },
    { year: 1975, name: 'R46', number: 500, width: 292, paint: 'url(#steel)' },
    { year: 1984, name: 'Redbird', number: 9327, width: 222, paint: '#d5221a' },
    { year: 2000, name: 'R142', number: 6301, width: 222, paint: 'url(#steel)' },
    { year: 2006, name: 'R160', number: 8713, width: 248, paint: 'url(#steel)' },
    { year: 2023, name: 'R211', number: 4060, width: 248, paint: 'url(#steel)' },
] as const;

type Car = (typeof fleet)[number];

export function carAt(year: number) {
    return fleet.findLast(car => car.year <= year) ?? fleet[0];
}

function rect(x: number, y: number, w: number, h: number, fill: string, r = 0) {
    return `<rect x="${x}" y="${y}" width="${w}" height="${h}" fill="${fill}" rx="${r}"/>`;
}

function repeat(n: number, shape: (i: number) => string) {
    return Array.from({ length: n }, (_, i) => shape(i)).join('');
}

const aluminum = '#434e56';
const steel = `<linearGradient id="steel" x2="0" y2="1">
    <stop stop-color="#ffffff"/><stop offset=".24" stop-color="#b4c0ca"/>
    <stop offset=".48" stop-color="#ffffff"/><stop offset=".7" stop-color="#dee4e8"/>
    <stop offset="1" stop-color="#808c94"/></linearGradient>`;

function truck(x: number) {
    return `<g transform="translate(${x} 50)">
    <path d="M-21-7H21L16 1H-16Z" fill="#111417"/>
    <path d="M-16-4h32M-8 0H8" stroke="#a0a9ab" stroke-width="2"/>
    ${[-13, 13].map(cx => `<circle cx="${cx}" r="5.5" fill="#08090c"/><circle cx="${cx}" r="2.75" fill="#a4aeb1"/>`).join('')}
    </g>`;
}

function windowPane(x: number, w: number, trim: string, split = false) {
    // At phone size a sash can be four pixels wide. Keep a distinct
    // strip of light above the dark glass, even below the roof shadow.
    const reflection = trim === aluminum ? '#a7c6d5' : '#ecc780';
    return rect(x - 1.1, 10.4, w + 2.2, 16.5, trim, 2.4) + rect(x, 11.5, w, 14.3, '#020912', 1.7) +
        rect(x + 1, 12.5, w - 2, 4.5, split ? reflection : '#496f86', 1) + (split ? rect(x, 17.2, w, 1.55, trim) : '');
}

function early({ year, width: w }: Car) {
    // Gibbs cars started with just the two end doors. The 1910 design
    // gave up a pair of windows for the first pneumatic center door.
    const trim = year === 1904 ? '#ffcb56' : '#f3ce71';
    const windows = repeat(14, i => {
        if (year === 1910 && (i === 6 || i === 7)) return '';
        const x = 22 + Math.floor(i / 2) * 26 + i % 2 * 11;
        return windowPane(x, 9.5, trim, true);
    });
    const doors = [4, w - 19, ...(year === 1910 ? [w / 2 - 8] : [])].map(x =>
        rect(x, 9, 15, 33, '#0005') + windowPane(x + 2, 11, trim) + rect(x + 2, 29, 11, 9, '#fff2')).join('');
    return rect(17, 1, w - 34, 6, '#14120f', 2) +
        repeat(13, i => rect(21 + i * 14, 2, 10, 2.7, '#e9d7ac')) +
        rect(3, 6, w - 6, 2, trim) + rect(21, 27, w - 42, 1.5, trim) + rect(20, 39, w - 40, 1.5, trim) +
        windows + doors + `<text x="${w / 2}" y="36" font-size="6.3" font-weight="bold" text-anchor="middle"
            letter-spacing="1.2" fill="${trim}">${year === 1904 ? 'INTERBOROUGH' : ''}</text>`;
}

function stripes({ year, width: w }: Car) {
    if (year === 1948) {
        return rect(2, 33, w - 4, 10, '#252f38') + rect(2, 30.5, w - 4, 3, '#ff6300') +
            rect(2, 8, w - 4, 1.9, '#ff6300');
    }
    if (year === 1963) {
        return rect(16, 7, w - 32, 24, '#002844', 12) + rect(17, 8, w - 34, 22, '#ffffff', 11) +
            rect(2, 32, w - 4, 2, '#ffffff');
    }
    if (year === 1975) {
        return rect(2, 28, w - 4, 9, '#013db4') + repeat(3, i => rect(2, 37 + 2 * i, w - 4, .9, '#394452'));
    }
    if (year === 2023) {
        return `<path d="M5 43 22 6h56L61 43Z" fill="#00235c"/>
            <path d="M9 43 26 6" stroke="#ffcd0d" stroke-width="4"/>
            <path d="M13 43 30 6" stroke="#ffffff" stroke-width="2"/>`;
    }
    return '';
}

function doubleDoors(car: Car) {
    const { year, width: w } = car;
    const modern = year >= 2000;
    const count = year === 1915 || w === 222 ? 3 : 4;
    const inset = year === 1915 ? 42 : year === 2023 ? 43 : 32;
    const pitch = (w - 2 * inset) / (count - 1);
    const trim = year <= 1932 ? '#e6ce94' : aluminum;
    const door = year === 2023 ? 26 : 21;
    const bank = (i: number) => {
        const center = inset + i * pitch, x = center - door / 2;
        const color = year === 2023 && !i ? '#003383' : year === 1963 ? '#ffffff' : car.paint;
        const opening = rect(x - 1, 8, door + 2, 35, '#0c0f13', 1) + rect(x, 9, door, 33, color) +
            (year === 1963 ? rect(x, 31, door, 11, car.paint) : '') +
            (year === 1948 ? rect(x, 33, door, 9, '#252f38') + rect(x, 31, door, 2, '#ff6300') : '') +
            rect(center - .7, 9, 1.4, 33, '#0c0f13') +
            repeat(2, j => windowPane(x + 2 + j * door / 2, door / 2 - 4, modern ? '#eef3f7' : trim));
        if (i === count - 1) return opening;
        const panes = year === 1915 ? 4 : year === 1932 ? 3 : year === 1948 || year === 1975 ? 2 : 1;
        const length = Math.min(pitch - door - 9, year === 2023 ? 20 : modern ? 22 : 48);
        const start = center + (pitch - length) / 2;
        const windows = repeat(panes, j => windowPane(start + j * (length + 3) / panes,
            (length + 3) / panes - 3, year === 2023 && !i ? '#f5f8ff' : trim, year < 2000));
        const sash = year === 1963 || year === 1984
            ? repeat(3, j => rect(start + 11.1 + 12 * j, 11, 1.8, 15, '#e1ded7')) : '';
        return opening + windows + sash + (modern && i === 0 ? rect(center + pitch / 2 - 10, 10, 20, 5.7, '#020409') +
            rect(center + pitch / 2 - 9, 12, 14, 1.6, '#ffae00') : '');
    };
    const ends = [6, w - 16].map(x => windowPane(x, 10, trim, !modern)).join('');
    const flag = modern ? rect(w - 18, 26, 14, 8, '#fff') +
        repeat(4, i => rect(w - 18, 26 + i * 2, 14, 1, '#cd1431')) + rect(w - 18, 26, 7, 4.4, '#003986') : '';
    return stripes(car) + ends + repeat(count, bank) + flag;
}

export function carGraphic(car: Car) {
    const { year, width: w, paint, number } = car;
    const roof = year <= 1932 ? '#14171c' : year === 1963 ? '#127788' : '#929ca1';
    const vents = year < 1915 ? '' : year <= 1932
        ? rect(14, .8, w - 28, 4, '#080b10', 2) + repeat(13, i => rect(18 + i * (w - 34) / 13, 2, 11, 1.8, '#a8a499'))
        : year < 1984
        ? repeat(10, i => rect(14 + i * (w - 24) / 10, 3, 10, 3, '#111316', 1))
        : rect(42, 1, w - 84, 5, '#34383b', 2) + repeat(2, i => rect(52 + i * (w - 142), 1, 38, 4, '#b0b5b7'));
    const plate = year >= 1948 ? rect(3, 30, 16, 7, '#030710', .6) : '';
    const stripe = year === 2000 ? rect(1, 8, 3, 35, '#dd1022') : '';
    return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${w} 56" width="${w}" height="56">
        <defs>${steel}</defs>
        <path d="M2 42h${w - 4}v4H2ZM57 46h${w - 114}v5H57Z" fill="#0c0c0c"/>
        ${truck(31)}${truck(w - 31)}
        <rect x="2" y="6" width="${w - 4}" height="37" rx="1" fill="${paint}" stroke="#101318" stroke-width="2"/>
        <path d="M2 7Q3 2 10 2H${w - 10}Q${w - 3} 2 ${w - 2} 7Z" fill="${roof}" stroke="#0c0c0c"/>
        ${vents}${year < 1915 ? early(car) : doubleDoors(car)}${stripe}
        ${plate}<text x="11" y="35.5" font-weight="bold" font-family="Helvetica,Arial,sans-serif"
            font-size="6.3" text-anchor="middle" fill="${year < 1948 ? '#ffe9a0' : '#fff'}">${number}</text>
        ${rect(3, 8, w - 6, 1, '#fff7')}${rect(2, 41, w - 4, 2.5, '#1119')}
    </svg>`;
}
