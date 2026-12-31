import { bearing, clamp, distance, mix, projection, type Pose } from '../world/roads.ts';
import { at, rails, wrapped, type Direction, type Exit } from './network.ts';

// The cursor always faces the front cab. Reversing changes the travelling
// end, never the orientation of the model in the world.
interface Cursor extends Direction {
    metres: number;
    locked?: { exits: Exit[]; index: number };
}

export interface Journey {
    readonly halfLength: number;
    cursor: Cursor;
    backing: boolean;
    // The approach, not the street name, owns its switch. Remember the
    // connection in both directions so backing out retraces a turn.
    settings: ReadonlyMap<Exit[], number>;
}

function length(line: number) {
    return rails[line].points.at(-1)!.metres;
}

export function board(pose: Pose, vehicleLength: number): Journey {
    const halfLength = vehicleLength / 2;
    const overhang = halfLength + 0.5;
    let best = Infinity;
    let cursor: Cursor | undefined;
    for (const [line, { street, points }] of rails.entries()) {
        // Board clear of a turnout so both ends of a newly selected
        // vehicle are on the same track, even when jumping via the map.
        if (!street || length(line) < overhang * 2) continue;
        for (let i = 1; i < points.length; i++) {
            const a = points[i - 1], b = points[i];
            if (b.metres < overhang || a.metres > length(line) - overhang) continue;
            const span = b.metres - a.metres;
            const t = projection(pose, { a, dx: b.x - a.x, dz: b.z - a.z, length: span });
            const metres = clamp(a.metres + span * t, overhang, length(line) - overhang);
            const heading = bearing(a, b);
            const d = distance(pose, mix(a, b, (metres - a.metres) / span)) + 3 * Math.abs(Math.sin(pose.heading - heading));
            if (d < best) {
                best = d;
                cursor = { line, metres, reverse: Math.cos(pose.heading - heading) < 0 };
            }
        }
    }
    if (!cursor) throw new Error('No track long enough for this vehicle');
    return { cursor, halfLength, settings: new Map(), backing: false };
}

function approach(cursor: Cursor, backing: boolean) {
    const reverse = cursor.reverse !== backing;
    const line = rails[cursor.line];
    const exits = reverse ? line.start : line.end;
    const remaining = reverse ? cursor.metres : length(cursor.line) - cursor.metres;
    return { exits, remaining, reverse };
}

function selected(cursor: Cursor, settings: Journey['settings'], exits: Exit[]) {
    if (cursor.locked?.exits === exits) return cursor.locked.index;
    return settings.get(exits) ?? exits.reduce((best, e, i) =>
        Math.abs(e.turn) < Math.abs(exits[best].turn) ? i : best, 0);
}

function enter(exit: Exit, backing: boolean): Cursor {
    return { line: exit.line, reverse: exit.reverse !== backing, metres: exit.reverse ? length(exit.line) : 0 };
}

function junction(run: Journey, overhang: number) {
    let cursor = run.cursor;
    let metres = -overhang;
    for (let i = 0; i < rails.length; i++) {
        const { exits, remaining } = approach(cursor, run.backing);
        metres += remaining;
        // At the buffers even a sub-millimetre remainder would otherwise
        // be added to the trip on every tick of a held accelerator.
        if (!exits.length) return { exits, metres: metres < 0.001 ? 0 : metres, index: 0 };
        const index = selected(cursor, run.settings, exits);
        // The nose has already entered this turnout. Its blades cannot
        // move under a car. Look through simple bends to the next choice.
        if ((metres > 0 || overhang === 0) && exits.length > 1) return { exits, metres, index };
        cursor = enter(exits[index], run.backing);
    }
    throw new Error('Unbroken circuit without a switch');
}

export function nextSwitch(run: Journey) {
    return junction(run, run.halfLength);
}

export function throwSwitch(run: Journey, step: -1 | 1 | 'cycle') {
    const { exits, index } = nextSwitch(run);
    if (exits.length < 2) return;
    const target = step === 'cycle' ? (index + 1) % exits.length : clamp(index + step, 0, exits.length - 1);
    if (target === index) return;
    // A loop can bring the same approach back as the next choice.
    // Save the occupied route on this visit only. A fresh cursor on
    // the next lap will read the new setting.
    const current = approach(run.cursor, run.backing);
    if (!run.cursor.locked && current.exits === exits && current.remaining <= run.halfLength) {
        run.cursor = { ...run.cursor, locked: { exits, index } };
    }
    run.settings = new Map(run.settings).set(exits, target);
}

// Moving the centre through a join sets the reciprocal points. Sampling a
// truck or preview must never commit a route. A blocked motion can discard
// the entire candidate without mutating the car's existing switches.
function walk(run: Journey, delta: number, commit: boolean) {
    let { cursor, settings } = run;
    const backing = delta < 0;
    let left = Math.abs(delta);
    for (;;) {
        const { exits, remaining, reverse } = approach(cursor, backing);
        if (left <= remaining || !exits.length) {
            const metres = cursor.metres + (reverse ? -1 : 1) * Math.min(remaining, left);
            const next = { ...cursor, metres };
            if (next.locked) {
                const gap = next.locked.exits === rails[next.line].start ? metres : length(next.line) - metres;
                if (gap > run.halfLength) delete next.locked;
            }
            return { cursor: next, settings, backing, halfLength: run.halfLength };
        }
        left -= remaining;
        const last = cursor.line;
        cursor = enter(exits[selected(cursor, settings, exits)], backing);
        if (commit) {
            const prior = approach(cursor, !backing).exits;
            if (prior.length > 1) settings = new Map(settings).set(prior, prior.findIndex(e => e.line === last));
        }
    }
}

export function onTrack(run: Journey, delta = 0): Pose {
    const { line, metres, reverse } = delta ? walk(run, delta, false).cursor : run.cursor;
    const p = at(rails[line].points, metres);
    return { ...p, heading: wrapped(p.heading + (reverse ? Math.PI : 0)) };
}

// Keep the lights on the committed branch until the vehicle passes
// through, even after the driver can set the next switch.
export function activeTurn(run: Journey) {
    const { cursor, backing } = run;
    if (!rails[cursor.line].street) {
        const previous = enter(approach(cursor, !backing).exits[0], !backing);
        if (approach(previous, backing).exits.length > 1) return cursor.line;
    }
    // A compulsory bend can end less than a cab length before the
    // switch. Light the route while the driver still has a choice.
    const { exits, index } = junction(run, 0);
    return exits[index]?.line;
}

export function routePreview(run: Journey) {
    // Trace through the junction far enough to see which street it takes.
    const fork = nextSwitch(run);
    const reach = run.halfLength + fork.metres + (fork.exits.length ? 75 : 0);
    const steps = Math.ceil(reach / 5);
    return Array.from({ length: steps + 1 }, (_, i) =>
        onTrack(run, reach * i / steps * (run.backing ? -1 : 1)));
}

// Allow for braking before tight street curves. Inspect the selected
// path instead of imposing a speed limit at every intersecting street.
export function safeSpeed(run: Journey, speed: number) {
    const overhang = run.halfLength;
    if (!speed) return speed;
    const sign = Math.sign(speed);
    const ahead = nextSwitch(run.backing === (speed < 0) ? run : { ...run, backing: speed < 0 });
    // A minimum crawl lets the last step reach the exact buffer stop.
    let squared = Math.min(speed ** 2, ahead.exits.length ? Infinity : Math.max(0.25, 8 * ahead.metres));
    if (squared > 36) {
        let heading = onTrack(run, -overhang * sign).heading;
        for (let s = -overhang; s < overhang + squared / 8; s += 10) {
            const next = onTrack(run, (s + 10) * sign).heading;
            const bend = Math.abs(wrapped(next - heading));
            if (bend > 0.01) squared = Math.min(squared, 40 / bend + 8 * Math.max(0, s - overhang));
            heading = next;
        }
    }
    return sign * Math.sqrt(squared);
}

export function rollOnRails(run: Journey, delta: number) {
    const direction = delta < 0;
    const approach = nextSwitch(direction === run.backing ? run : { ...run, backing: direction });
    const stop = !approach.exits.length && approach.metres <= Math.abs(delta);
    const travel = stop ? Math.sign(delta) * approach.metres : delta;
    return { run: { ...walk(run, travel, true), backing: direction }, stop, travel };
}
