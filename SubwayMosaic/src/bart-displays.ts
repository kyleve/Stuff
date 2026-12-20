import { rect, text, type BayPanel, type BaySign, type BayStyle, type Measure, type View } from './bay-art.ts';

const lamps = new Map([
    ['Blue', '#25b7ff'], ['Yellow', '#ffdc3f'], ['Green', '#47e984'], ['Red', '#fe4942'], ['Orange', '#ff9021'],
]);

// Mask the light between LEDs instead of cutting the letters into paths.
// The text stays editable and the matrix pitch is independent of its length.
function matrix(pitch: number) {
    return `<pattern id="grid" patternUnits="userSpaceOnUse" width="${pitch}" height="${pitch}">
        <path d="M0 ${pitch}V0H${pitch}" stroke="#000" stroke-opacity=".6" stroke-width="${pitch * 0.32}" fill="none"/>
    </pattern>`;
}

function windshield({ x, y, width, height }: View) {
    return `<defs>
        <linearGradient id="shell" x2="0" y2="1">
            <stop stop-color="#fbfdff"/><stop offset=".25" stop-color="#aab5bc"/><stop offset=".8" stop-color="#e0e4e7"/>
        </linearGradient>
        <linearGradient id="window" x2=".12" y2=".95">
            <stop stop-color="#17212a"/><stop offset=".4" stop-color="#3f5c75"/><stop offset="1" stop-color="#121c2b"/>
        </linearGradient>
    </defs>` + rect(x, y, width, height, 'url(#shell)') +
        `<path fill="#131820" d="M-140 -82Q590 -82 809 -60Q861 -54 864 -16L960 630Q959 700 897 710L640 751H-140Z"/>
        <path fill="url(#window)" d="M-77 -42H772Q790 -42 794 -20L885 611Q888 642 852 648L599 688H-77Z"/>
        <path fill="#c3dbed" opacity=".09" d="M-77 420 665 -42H776L-77 520ZM-77 543 791 -11 795 16 -77 577Z"/>
        <path fill="#121a23" opacity=".7" d="M-77 688 755 240 768 254 -30 688Z"/>`;
}

function destination(sign: BaySign, measure: Measure): BayPanel {
    const lamp = lamps.get(sign.option) ?? '#25b7ff';
    const face = `<defs>${matrix(4)}</defs>` + rect(0, 0, 736, 88, '#0b0e12') + rect(12, 12, 712, 64, '#37373a')
        + rect(12, 12, 64, 64, lamp) + text(measure, sign.name, 400, 57, 59, 636, '#ffb44d', 700, 'middle')
        + rect(12, 12, 712, 64, 'url(#grid)');
    return { width: 736, height: 88, face, background: windshield };
}

function canopy({ x, y, width, height }: View) {
    return `<defs><pattern id="rafters" patternUnits="userSpaceOnUse" width="29" height="29" patternTransform="skewX(-18)">
        ${rect(0, 0, 29, 29, '#433a32')}${rect(0, 0, 24, 29, '#70655a')}${rect(0, 0, 4, 29, '#928473')}
    </pattern></defs>` + rect(x, y, width, height, 'url(#rafters)')
        + rect(x, -54, width, 14, '#463832') + rect(x, -53, width, 8, '#958b79')
        + rect(76, -40, 12, 40, '#232427') + rect(412, -40, 12, 40, '#232427');
}

function arrival(sign: BaySign, measure: Measure): BayPanel {
    const first = 115 - (sign.line ? 22 : 0) - (sign.detail ? 21 : 0);
    const face = `<defs>${matrix(3)}
        <radialGradient id="led"><stop stop-color="#791214"/><stop offset="1" stop-color="#280d0e"/></radialGradient>
        <filter id="halo" color-interpolation-filters="sRGB" x="-40%" y="-50%" width="180%" height="200%">
            <feDropShadow dx="0" dy="0" stdDeviation="4" flood-color="#ff130a"/>
        </filter>
    </defs>` + rect(0, 0, 500, 182, '#1e1b19') + rect(0, 0, 500, 17, '#090706') + rect(0, 0, 500, 2, '#4a4640')
        + rect(24, 33, 452, 128, 'url(#led)') + rect(0, 180, 500, 2, '#837872')
        + `<circle cx="99" cy="25" r="3" fill="#81786b"/><circle cx="401" cy="25" r="3" fill="#81786b"/>`
        + '<g filter="url(#halo)">'
        + [sign.name, sign.line, sign.detail].map((line, i) =>
            text(measure, line.toUpperCase(), 250, i === 2 ? 152 : first + i * 44, i === 2 ? 31 : 49,
                436, '#ffb199', 700, 'middle', 'Menlo, Consolas, monospace')).join('') + '</g>'
        + rect(24, 33, 452, 128, 'url(#grid)')
        + text(measure, 'PLATFORM ' + sign.option, 24, 177, 18, 185, '#edeadf');
    return { width: 500, height: 182, face, background: canopy };
}

const airport = 'https://commons.wikimedia.org/wiki/File:SFO%E2%80%93Millbrae_Shuttle_at_SFIA,_2025.jpg';

export const bartDisplays: BayStyle[] = [
    {
        id: 'bart-vehicle', family: 'bartTrain', title: 'Fleet of the Future', render: destination,
        nameLabel: 'Destination', nameLimit: 24, optionLabel: 'Line color', options: [...lamps.keys()],
        examples: [
            { title: 'Daly City · Blue Line', name: 'Daly City', source: 'https://www.bart.gov/about/projects/cars' },
            { title: 'Open House · 2016', name: 'Open House', source: 'https://commons.wikimedia.org/wiki/File:BART_D_car_on_display_at_Dublin-Pleasanton,_October_2016.jpg' },
        ],
    },
    {
        id: 'bart-arrival', family: 'bartTrain', title: 'Platform arrival board', render: arrival,
        nameLabel: 'First line', lineLabel: 'Second line', detailLabel: 'Third line', nameLimit: 24, lineLimit: 24, detailLimit: 24,
        optionLabel: 'Platform', options: ['1', '2', '3', '4'],
        examples: [
            { title: 'Millbrae · Caltrain', name: 'Millbrae', line: '/ Caltrain', detail: '8-car, YL line', option: '2', source: airport },
            { title: 'San Francisco · Antioch', name: 'San Francisco', line: 'Antioch', detail: '8-car, YL line', source: airport },
            { title: 'Last ride · 2024', name: 'Welcome to', line: 'The final ride of', detail: 'the first fleet.', option: '3', source: 'https://www.bart.gov/news/articles/2024/news20240425-0' },
        ],
    },
];
