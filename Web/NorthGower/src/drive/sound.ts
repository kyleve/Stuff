import { powell } from '../cable/dimensions.ts';
import { onboard } from '../car/vehicles.ts';
import { mapMuni } from '../muni/dimensions.ts';
import { clamp } from '../world/roads.ts';
import { transmission, type Car } from './car.ts';
import { doorSeconds, hasPassengerDoors, type Doors } from './doors.ts';

function mixer() {
    const context = new AudioContext();
    const output = context.createGain();
    output.gain.value = 0;
    output.connect(context.destination);
    const samples = new Map<string, AudioBuffer>();

    async function load(name: string, signal: AbortSignal) {
        const saved = samples.get(name);
        if (saved) return saved;
        const response = await fetch(import.meta.env.BASE_URL + 'sounds/' + name + '.wav', { signal });
        if (!response.ok) throw new Error('Could not load ' + name + ' sound');
        const buffer = await context.decodeAudioData(await response.arrayBuffer());
        samples.set(name, buffer);
        return buffer;
    }

    function loop(buffer: AudioBuffer, signal: AbortSignal) {
        const volume = context.createGain();
        volume.gain.value = 0;
        const source = context.createBufferSource();
        source.buffer = buffer;
        source.loop = true;
        source.connect(volume).connect(output);
        source.start();
        signal.addEventListener('abort', () => {
            source.stop();
            volume.disconnect();
        });
        return (rate: number, level: number) => {
            source.playbackRate.setTargetAtTime(rate, context.currentTime, 0.068);
            volume.gain.setTargetAtTime(level, context.currentTime, 0.049);
        };
    }

    async function tracks<Name extends string>(signal: AbortSignal, ...names: Name[]) {
        // A switch during decoding retires the whole request. Check it
        // once more before starting any of the loops in this group.
        const buffers = await Promise.all(names.map(name => load(name, signal)));
        signal.throwIfAborted();
        const players = {} as Record<Name, ReturnType<typeof loop>>;
        for (const [i, name] of names.entries()) players[name] = loop(buffers[i], signal);
        return players;
    }

    async function opel(signal: AbortSignal) {
        const { idle, run, road } = await tracks(signal, 'idle', 'run', 'road');
        return (car: Car, throttle: boolean) => {
            const { rpm, gear } = transmission(car.speed);
            const power = throttle || gear === -1;
            const revs = rpm + (power ? 260 : 0);
            const speed = Math.abs(car.speed);
            // Match the four-cylinder firing rates through the fade.
            const blend = clamp((revs - 1250) / 1120, 0, 1);
            idle(Math.min(2, (revs + 80) / 1200), (1 - blend) * (power ? 0.69 : 0.44));
            run(Math.max(0.28, revs / 4650), blend * (power ? 0.8 : 0.46));
            const noise = Math.min(0.31, speed * 0.009) * (car.offRoad || car.brakes ? 1.6 : 1);
            road(car.impact ? 0.46 : 0.61 + speed * 0.024, Math.max(noise, 0.79 * car.impact));
        };
    }

    async function r68(signal: AbortSignal) {
        const { compressor, traction, airbrake, road } = await tracks(signal, 'compressor', 'traction', 'airbrake', 'road');
        return (car: Car, throttle: boolean) => {
            const speed = Math.abs(car.speed);
            // The compressor runs independently of the traction motors.
            compressor(1, 0.42);
            traction(0.48 + speed * 0.066, Math.min(1, speed * 0.73) * (throttle || car.speed < 0 ? 0.78 : 0.31));
            airbrake(1, car.brakes ? Math.min(0.59, speed * 0.25) : 0);
            road(0.48 + speed * 0.016, Math.max(speed * 0.008, car.impact * 0.83));
        };
    }

    function bell(buffer: AudioBuffer, signal: AbortSignal) {
        let source: AudioBufferSourceNode | undefined;
        function stop() { source?.stop(); }
        signal.addEventListener('abort', stop);
        return {
            stop,
            ring(delay = 0) {
                stop();
                source = context.createBufferSource();
                source.buffer = buffer;
                source.connect(output);
                source.start(context.currentTime + delay);
            },
        };
    }

    async function cableCar(signal: AbortSignal) {
        const { cable, road } = await tracks(signal, 'cable', 'road');
        return (car: Car) => {
            const speed = Math.abs(car.speed) / powell.cableSpeed;
            // There is no onboard motor. The rumble follows the wheels
            // as the car coasts, even with the grip released.
            cable(0.54 + speed * 0.46, Math.min(1, speed * 4) * (0.36 + speed * 0.36));
            road(0.45 + speed * 0.24, Math.max(speed * (car.brakes ? 0.33 : 0.062), car.impact * 0.8));
        };
    }

    async function streetcar(motor: string, chime: string, signal: AbortSignal, stopped: boolean) {
        const [gong, loops] = await Promise.all([
            load(chime, signal), tracks(signal, motor, 'airbrake', 'road'),
        ]);
        const { airbrake, road } = loops;
        const traction = loops[motor];
        const chimePlayer = bell(gong, signal);
        return (car: Car, throttle: boolean) => {
            const speed = Math.abs(car.speed);
            // Ring once on a forward departure. Enabling sound mid-trip
            // and letting go of the accelerator must both stay quiet.
            if (!speed) stopped = true;
            if (stopped && speed > 0.45) {
                stopped = false;
                if (car.speed > 0 && throttle) chimePlayer.ring();
            }
            const power = throttle || car.speed < 0 || car.brakes;
            traction(0.62 + speed * 0.064, 0.12 + Math.min(1, speed / 2) * (power ? 0.68 : 0.36));
            airbrake(1.29, car.brakes ? Math.min(0.31, speed * 0.16) : 0);
            road(0.59 + speed * 0.023, Math.max(speed * 0.012, car.impact * 0.74));
        };
    }

    async function doorSounds(signal: AbortSignal) {
        const [open, close] = await Promise.all([load('dooropen', signal), load('doorclose', signal)]);
        let source: AudioBufferSourceNode | undefined;
        let direction: 'opening' | 'closing' | undefined;
        let started = 0;
        function stop() {
            source?.stop();
            source = undefined;
            direction = undefined;
        }
        signal.addEventListener('abort', stop);
        return {
            stop,
            update(state: Doors) {
                if (typeof state === 'string') {
                    // Let the latch decay naturally after the panel stops.
                    if ((direction === 'opening' && state === 'closed') || (direction === 'closing' && state === 'open')) stop();
                    direction = undefined;
                    return;
                }
                const opening = state.motion === 'opening';
                const offset = (opening ? state.progress : 1 - state.progress) * doorSeconds;
                // Graphics can stall while the audio clock keeps running.
                if (direction === state.motion && Math.abs(context.currentTime - started - offset) < 0.25) return;
                stop();
                direction = state.motion;
                started = context.currentTime - offset;
                source = context.createBufferSource();
                source.buffer = opening ? open : close;
                source.connect(output);
                // When reversed mid-slide, the latch still lands on the last frame.
                source.start(0, offset);
            },
        };
    }

    const engines = {
        opel, r68, powell: cableCar,
        gvb15g: streetcar.bind(null, 'tram', 'gong'),
        ...mapMuni(car => streetcar.bind(null, car.id, 'munibell')),
    };
    return {
        close() { void context.close(); },
        mute(muted: boolean) {
            output.gain.setTargetAtTime(muted ? 0 : 0.68, context.currentTime, 0.032);
        },
        // A driver can already be moving by the time the audio has decoded.
        async start({ vehicle, speed }: Car, signal: AbortSignal) {
            await context.resume();
            signal.throwIfAborted();
            const [update, doors, gong] = await Promise.all([
                engines[vehicle](signal, speed === 0),
                hasPassengerDoors(vehicle) ? doorSounds(signal) : undefined,
                onboard[vehicle] === 'bell' ? load('cablebell', signal) : undefined,
            ]);
            return { update, doors, bell: gong && bell(gong, signal) };
        },
    };
}

type Mixer = ReturnType<typeof mixer>;

export function sound(signal: AbortSignal) {
    let audio: Mixer | undefined;
    let active: AbortController | undefined;
    let play: Awaited<ReturnType<Mixer['start']>> | undefined;
    let paused = false;
    let pendingBell = false;
    signal.addEventListener('abort', () => {
        active?.abort();
        audio?.close();
    });
    return {
        get enabled() { return !!active; },
        async select(car?: Car) {
            active?.abort();
            play = undefined;
            pendingBell = false;
            if (!car) {
                active = undefined;
                audio?.mute(true);
                return 'off';
            }
            const request = new AbortController();
            active = request;
            try {
                audio ??= mixer();
                const update = await audio.start(car, request.signal);
                if (request.signal.aborted) return;
                play = update;
                audio.mute(paused);
                // Let the output fade up before the first attack. A pause
                // or vehicle change cancels a tap made during decoding.
                if (pendingBell) play.bell?.ring(0.045);
                pendingBell = false;
                return 'on';
            } catch {
                if (request.signal.aborted) return;
                request.abort();
                active = undefined;
                return 'unavailable';
            }
        },
        ring() {
            if (!active || paused) return;
            if (play) play.bell?.ring();
            else pendingBell = true;
        },
        pause(value: boolean) {
            paused = value;
            if (paused) {
                pendingBell = false;
                play?.doors?.stop();
                play?.bell?.stop();
            }
            if (play) audio?.mute(paused);
        },
        update(car: Car, throttle: boolean) {
            play?.doors?.update(car.doors);
            play?.update(car, throttle);
        },
    };
}
