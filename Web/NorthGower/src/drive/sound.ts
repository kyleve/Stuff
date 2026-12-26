import type { Vehicle } from '../car/vehicles.ts';
import { clamp } from '../world/roads.ts';
import { transmission, type Car } from './car.ts';

const effects = {
    opel: ['idle', 'run', 'road'],
    r68: ['compressor', 'traction', 'airbrake', 'road'],
} satisfies Record<Vehicle, string[]>;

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

    return {
        close() { void context.close(); },
        mute(muted: boolean) {
            output.gain.setTargetAtTime(muted ? 0 : 0.68, context.currentTime, 0.032);
        },
        async start(vehicle: Vehicle, signal: AbortSignal) {
            await context.resume();
            signal.throwIfAborted();
            // Wait for the current vehicle's whole set before starting a
            // loop. A switch during decoding retires the old request too.
            const buffers = await Promise.all(effects[vehicle].map(name => load(name, signal)));
            signal.throwIfAborted();
            const tracks = buffers.map(buffer => loop(buffer, signal));
            if (vehicle === 'r68') {
                const [compressor, traction, air, road] = tracks;
                return (car: Car, throttle: boolean) => {
                    const speed = Math.abs(car.speed);
                    // The compressor runs independently of the traction motors.
                    compressor(1, 0.42);
                    traction(0.48 + speed * 0.066, Math.min(1, speed * 0.73) * (throttle || car.speed < 0 ? 0.78 : 0.31));
                    air(1, car.brakes ? Math.min(0.59, speed * 0.25) : 0);
                    road(0.48 + speed * 0.016, Math.max(speed * 0.008, car.impact * 0.83));
                };
            }
            const [idle, running, tyres] = tracks;
            return (car: Car, throttle: boolean) => {
                const { rpm, gear } = transmission(car.speed);
                const power = throttle || gear === -1;
                const revs = rpm + (power ? 260 : 0);
                const speed = Math.abs(car.speed);
                // Match the four-cylinder firing rates through the fade.
                const blend = clamp((revs - 1250) / 1120, 0, 1);
                idle(Math.min(2, (revs + 80) / 1200), (1 - blend) * (power ? 0.69 : 0.44));
                running(Math.max(0.28, revs / 4650), blend * (power ? 0.8 : 0.46));
                const road = Math.min(0.31, speed * 0.009) * (car.offRoad || car.brakes ? 1.6 : 1);
                tyres(car.impact ? 0.46 : 0.61 + speed * 0.024, Math.max(road, 0.79 * car.impact));
            };
        },
    };
}

export function sound(signal: AbortSignal) {
    let audio: ReturnType<typeof mixer> | undefined;
    let active: AbortController | undefined;
    let play: ((car: Car, throttle: boolean) => void) | undefined;
    let paused = false;
    signal.addEventListener('abort', () => {
        active?.abort();
        audio?.close();
    });
    return {
        get enabled() { return !!active; },
        async select(vehicle?: Vehicle) {
            active?.abort();
            play = undefined;
            if (!vehicle) {
                active = undefined;
                audio?.mute(true);
                return 'off';
            }
            const request = new AbortController();
            active = request;
            try {
                audio ??= mixer();
                const update = await audio.start(vehicle, request.signal);
                if (request.signal.aborted) return;
                play = update;
                audio.mute(paused);
                return 'on';
            } catch {
                if (request.signal.aborted) return;
                request.abort();
                active = undefined;
                return 'unavailable';
            }
        },
        pause(value: boolean) {
            paused = value;
            if (play) audio?.mute(paused);
        },
        update(car: Car, throttle: boolean) {
            play?.(car, throttle);
        },
    };
}
