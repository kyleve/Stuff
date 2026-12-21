import { fontFamily } from '../sign-layout.ts';
import { rect, text, type BayPanel, type BaySign, type BayStyle, type Measure, type View } from '../bay/bay-art.ts';

const lamps = new Map([
    ['Blue', '#25b7ff'], ['Yellow', '#ffdc3f'], ['Green', '#47e984'], ['Red', '#fe4942'], ['Orange', '#ff9021'],
]);

// Reserve a full em above the baseline for accents such as the É in
// SAN JOSÉ. The lamp mask clips everything above the first diode row.
function hasMarks(value: string) {
    return /\p{M}/u.test(value.normalize('NFD'));
}

// Both the editable lettering and the raster lamp mask use this layout.
// The Fleet of the Future line color occupies a full 16 by 16 module.
export function bartMatrix(sign: BaySign) {
    if (sign.style === 'bart-vehicle') {
        const accented = hasMarks(sign.name);
        return {
            x: 12, y: 12, pitch: 4, columns: 178, rows: 16, route: lamps.get(sign.option) ?? '#25b7ff',
            // Reserve one lamp of tracking before fitting long destinations.
            family: fontFamily, weight: 700, spacing: 4,
            lines: [{ value: sign.name, center: 400, baseline: accented ? 63 : 59, size: accented ? 51 : 59, maxWidth: 636 }],
        };
    }
    const first = 115 - (sign.line ? 22 : 0) - (sign.detail ? 21 : 0);
    return {
        x: 25, y: 34, pitch: 2.5, columns: 180, rows: 50, route: '',
        family: 'Menlo, Consolas, monospace', weight: 400, spacing: 0,
        lines: [sign.name, sign.line, sign.detail].map((value, i) => ({
            value: value.toUpperCase(), center: 250, baseline: i === 2 ? 152 : first + i * 44,
            size: i === 2 ? 30 : hasMarks(value) ? 37 : 46, maxWidth: 436,
        })),
    };
}

function matrix(sign: BaySign, measure: Measure) {
    const { x, y, pitch, rows, columns, route, lines, family, weight, spacing } = bartMatrix(sign);
    const width = columns * pitch, height = rows * pitch;
    return `<defs><pattern id="grid" patternUnits="userSpaceOnUse" x="${x}" y="${y}" width="${pitch}" height="${pitch}">
        <path d="M0 ${pitch}V0H${pitch}" stroke="#000" stroke-opacity=".68" stroke-width="${pitch * .32}" fill="none"/>
    </pattern></defs>` + rect(x, y, width, height, route ? '#37373a' : '#3d0e13')
        + (route ? rect(x, y, height, height, route) : '')
        + lines.map(line => text(measure, line.value, line.center, line.baseline, line.size, line.maxWidth,
            route ? '#ffb44d' : '#ff5645', weight, 'middle', family, spacing)).join('')
        + rect(x, y, width, height, 'url(#grid)');
}

export const windshieldPath = 'M-156 -196Q400 -169 764 -84Q832 -69 836 29L975 1336Q582 1484 -156 1484Z';

function windshield({ x, y, width, height }: View) {
    return `<defs>
        <linearGradient id="shell" x2="0" gradientUnits="userSpaceOnUse" y1="-295" y2="0">
            <stop stop-color="#f3f6f5"/><stop offset=".34" stop-color="#8393a3"/><stop offset=".85" stop-color="#e0e4e7"/>
        </linearGradient>
        <linearGradient id="window" x2=".24" y2="1">
            <stop stop-color="#121620"/><stop offset=".55" stop-color="#27374b"/><stop offset="1" stop-color="#171718"/>
        </linearGradient>
        <linearGradient id="sky" x2="0" y2="1">
            <stop stop-color="#334659"/><stop offset="1" stop-color="#a1b4bf"/>
        </linearGradient>
    </defs>` + rect(x, y, width, height, 'url(#sky)') + `
        <path fill="url(#shell)" d="M-3050 -265Q-1050 -475 750 -245Q1020 -210 1046 90L1250 5000H-3050Z"/>
        <path fill="#0a1017" stroke="#969fa7" stroke-width="6" d="M-186 -208Q400 -180 769 -95Q843 -78 847 28L987 1342Q592 1500 -186 1500Z"/>
        <path fill="url(#window)" d="${windshieldPath}"/>
        <path fill="#080c11" d="M-155 -68H831L834 -50H-136V1480H-155Z"/>
        <path fill="#141f28" d="M-188 -240H-1150V1500H-188Z"/>
        <path fill="#090f17" stroke="#455261" stroke-width="8" d="M-213 -180H-1050V1240H-213Z"/>
        <path fill="#142532" d="M-12 188Q-12 154 19 154H763Q791 154 793 188L899 1140Q899 1215 822 1215H9Q-12 1215 -12 1187Z"/>
        <path fill="#778481" opacity=".55" d="M15 1050H785V1193H15Z"/>
        <path fill="#d2dcdb" opacity=".45" d="M125 1046L157 941H663L704 1046Z"/>`;
}

function destination(sign: BaySign, measure: Measure): BayPanel {
    const face = rect(0, 0, 736, 88, '#10151b') + rect(8, 7, 720, 74, '#06090c') + matrix(sign, measure);
    return { width: 736, height: 88, face, background: windshield };
}

function canopy({ x, y, width, height }: View) {
    return `<defs>
        <linearGradient id="flute">
            <stop stop-color="#090a0e"/><stop offset=".09" stop-color="#37312e"/>
            <stop offset=".27" stop-color="#9c8c76"/><stop offset=".83" stop-color="#5a4e42"/><stop offset="1" stop-color="#211d1b"/>
        </linearGradient>
        <pattern id="rafters" patternUnits="userSpaceOnUse" width="46" height="286" patternTransform="skewX(-16)">
            ${rect(0, 0, 46, 286, 'url(#flute)')}${rect(0, 0, 5, 286, '#a4947e')}${rect(0, 0, 1, 286, '#dfcdb5')}
            ${rect(0, 0, 46, 1, '#312d25')}${rect(0, 1, 46, 1, '#b8a991')}
        </pattern>
        <pattern id="fixtures" patternUnits="userSpaceOnUse" width="460" height="286" patternTransform="skewX(-16)" x="55">
            ${rect(1, 0, 44, 286, '#353437')}${rect(6, 0, 35, 286, '#bbb5a4')}
            ${rect(10, 8, 27, 274, '#f7f1df')}${rect(14, 9, 19, 272, '#ffffff')}
            ${rect(1, 16, 42, 3, '#8e8982')}${rect(1, 265, 42, 3, '#8e8982')}
        </pattern>
    </defs>` + rect(x, y, width, height, 'url(#rafters)') + rect(x, y, width, height, 'url(#fixtures)')
        + rect(x, -54, width, 14, '#463832') + rect(x, -53, width, 8, '#958b79')
        + rect(76, -40, 12, 40, '#232427') + rect(412, -40, 12, 40, '#232427');
}

function arrival(sign: BaySign, measure: Measure): BayPanel {
    const face = `<defs>
        <linearGradient id="cabinet" x2=".08" y2="1">
            <stop stop-color="#050406"/><stop offset=".24" stop-color="#242124"/><stop offset="1" stop-color="#353035"/>
        </linearGradient>
        <linearGradient id="hood" x2="0" y2="1">
            <stop stop-color="#867869"/><stop offset=".11" stop-color="#251d1d"/><stop offset="1" stop-color="#080709"/>
        </linearGradient>
    </defs>` + rect(0, 0, 500, 182, 'url(#cabinet)') + rect(0, 0, 500, 16, 'url(#hood)')
        + rect(22, 31, 456, 131, '#0b0809') + matrix(sign, measure)
        + rect(23, 162, 128, 17, '#171317') + text(measure, 'PLATFORM ' + sign.option, 25, 177, 18, 124, '#edeadf')
        + rect(0, 180, 500, 2, '#837872');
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
            { title: 'San Francisco · Blue Line', name: 'San Francisco', source: 'https://www.bart.gov/news/articles/2016/news20160329' },
            { title: 'San Bruno · Red Line', name: 'SAN BRUNO', option: 'Red', source: 'https://www.transitcx.org/post/cx-and-train-car-design' },
        ],
    },
    {
        id: 'bart-arrival', family: 'bartArrivals', title: 'Platform arrival board', render: arrival,
        nameLabel: 'First line', lineLabel: 'Second line', detailLabel: 'Third line', nameLimit: 24, lineLimit: 24, detailLimit: 24,
        optionLabel: 'Platform', options: ['1', '2', '3', '4'],
        examples: [
            { title: 'Millbrae · Caltrain', name: 'Millbrae', line: '/ Caltrain', detail: '8-car, YL line', option: '2', source: airport },
            { title: 'San Francisco · Antioch', name: 'San Francisco', line: 'Antioch', detail: '8-car, YL line', source: airport },
            { title: 'Last ride · 2024', name: 'Welcome to', line: 'The final ride of', detail: 'the first fleet.', option: '3', source: 'https://www.bart.gov/news/articles/2024/news20240425-0' },
            { title: 'Richmond · Red Line', name: 'Richmond', line: '6-car, RD line',
                source: 'https://www.bart.gov/news/articles/2025/news20250502-0' },
            { title: 'OAK Airport · Berryessa', name: 'OAK Airport', line: '/Berryessa', detail: '7-car, 3-door', option: '2',
                source: 'https://www.flyertalk.com/forum/san-francisco/2110346-oak-finally-gets-some-bart-love.html' },
            { title: 'San Francisco · SFO Airport', name: 'San Francisco', line: '/ SFO Airport', detail: '8-car, YL line', option: '2',
                source: 'https://pbs.twimg.com/media/F5v2bNRbQAAIwx3.jpg' },
            { title: 'SFO Airport via Millbrae', name: 'SF/Millbrae/', line: 'SFO Airport', detail: '10-car, 2-door', option: '2',
                source: 'https://www.flyertalk.com/forum/san-francisco/2058341-bart-sfo-note-difference-between-sfo-bound-millbrae-sfo-bound.html' },
            { title: 'Fleet of the Future · 2016', name: 'Fleet of the Future',
                source: 'https://www.bart.gov/news/articles/2016/news20160921' },
        ],
    },
];
