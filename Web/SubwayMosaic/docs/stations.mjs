import { readFileSync, writeFileSync } from 'node:fs';
import { atStop, stationIndex, stops } from '../src/archive/index.ts';
import { retired } from '../src/archive/history/places.ts';
import { backgroundFor, hasFullPlatform } from '../src/mosaic/walls/catalog.ts';

// Keep the reading guide above the tables editable.
const file = new URL('../STATIONS.md', import.meta.url);
const source = readFileSync(file, 'utf8');
const heading = '\n## Coverage\n';
const start = source.indexOf(heading);
if (start < 0) throw new Error('Missing Coverage heading in STATIONS.md');
const lines = [source.slice(0, start), '## Coverage', '',
    '| Borough | Total | Mosaic | Signs only | None |',
    '| --- | ---: | ---: | ---: | ---: |',
];

const findStops = stationIndex(stops.concat(retired));
const platforms = findStops({}).map(stop => ({
    stop, entries: atStop(stop, {}).map(work => work.entry),
}));
const active = platforms.filter(p => !p.stop.closed);
const closed = platforms.filter(p => p.stop.closed);
const boroughs = Map.groupBy(active, p => p.stop.borough);

function stationCount(rows) {
    return new Set(rows.map(row => row.stop.id)).size;
}

function totals(name, rows) {
    const total = stationCount(rows);
    const mosaic = stationCount(rows.filter(row => row.entries.some(e => e.family === 'mosaic')));
    const modeled = stationCount(rows.filter(row => row.entries.length));
    lines.push(`| ${name} | ${total} | ${mosaic} | ${modeled - mosaic} | ${total - modeled} |`);
}

function designLink({ name, source, detail, family, design }) {
    const title = source ? `[${name}](<${source}>)` : name + ' (illustration)';
    if (family === 'station') return `${title} · **Station** · ${detail}`;
    if (family === 'wayfinding') return `${title} · **Wayfinding** · ${detail}`;
    const wide = hasFullPlatform(backgroundFor(design)) ? ' · **Wide**' : '';
    return `${title} · ${detail}${wide}`;
}

function table(name, rows) {
    lines.push('', '## ' + name, '',
        '| Station and service | Editable designs |',
        '| --- | --- |');
    for (const { stop, entries } of rows) {
        const code = stop.closed ? `Closed ${stop.closed}` : '`' + stop.gtfs + '`';
        const service = stop.routes.length ? ' · ' + stop.routes.join(' ') : '';
        const location = `**${stop.name}**${service}<br>${code} · ${stop.division} ${stop.line}`;
        const designs = entries.map(designLink).join('<br>') || 'No design yet';
        lines.push(`| ${location} | ${designs} |`);
    }
}

const order = ['Manhattan', 'Bronx', 'Brooklyn', 'Queens'];
for (const name of order) totals(`[${name}](#${name.toLowerCase()})`, boroughs.get(name));
totals('**Citywide**', active);
const entries = platforms.flatMap(p => p.entries);
const exampleCount = family => entries.filter(entry => entry.family === family).length;
lines.push('', `Across ${active.length} active platform groups and ${closed.length} closed platforms, the archive contains **${entries.length} editable designs**.\n` +
    `The [history map](README.md#ride-the-subway-through-time) includes ${closed.filter(p => !p.entries.length).length} former stops with no designs yet.\n` +
    `The mosaic editor has ${exampleCount('mosaic')} examples. ` +
    `The modern sign editors have ${exampleCount('station')} station signs and ${exampleCount('wayfinding')} wayfinding boards.`);
for (const name of order) table(name, boroughs.get(name));
table('Closed platforms', closed);
lines.push('', '## Updating the index', '',
    'After changing the [archive](src/archive/index.ts) or [station library](src/editor/catalog.ts), ' +
    'run `mise exec -- node Web/SubwayMosaic/docs/stations.mjs` from the repository root. ' +
    'The command rebuilds this file from **Coverage** onward.');
writeFileSync(file, lines.join('\n') + '\n');
