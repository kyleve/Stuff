import { clamp } from '../world/roads.ts';
import { transmission, type Car } from './car.ts';

async function motor(context: AudioContext, signal: AbortSignal) {
    async function load(name: string) {
        const response = await fetch(import.meta.env.BASE_URL + 'sounds/' + name + '.wav', { signal });
        if (!response.ok) throw new Error('Could not load ' + name + ' sound');
        return context.decodeAudioData(await response.arrayBuffer());
    }
    // Wait for the complete set before starting a loop. A failed download
    // can then be retried without leaving an extra motor running.
    const buffers = await Promise.all([load('idle'), load('run'), load('road')]);
    signal.throwIfAborted();
    const output = context.createGain();
    output.gain.value = 0;
    output.connect(context.destination);
    const [idle, running, tyres] = buffers.map(buffer => {
        const volume = context.createGain();
        volume.gain.value = 0;
        const source = context.createBufferSource();
        source.buffer = buffer;
        source.loop = true;
        source.connect(volume).connect(output);
        source.start();
        return (rate: number, level: number) => {
            source.playbackRate.setTargetAtTime(rate, context.currentTime, 0.068);
            volume.gain.setTargetAtTime(level, context.currentTime, 0.049);
        };
    });
    return {
        mute(muted: boolean) {
            output.gain.setTargetAtTime(muted ? 0 : 0.68, context.currentTime, 0.032);
        },
        update(car: Car, throttle: boolean) {
            const { rpm, gear } = transmission(car.speed);
            const power = throttle || gear === -1;
            const revs = rpm + (power ? 260 : 0);
            const speed = Math.abs(car.speed);
            // The idle pulse is near 40 Hz and the running engine is near
            // 155 Hz. Match the four-cylinder firing rates through the fade.
            const blend = clamp((revs - 1250) / 1120, 0, 1);
            idle(Math.min(2, (revs + 80) / 1200), (1 - blend) * (power ? 0.69 : 0.44));
            running(Math.max(0.28, revs / 4650), blend * (power ? 0.8 : 0.46));
            const rough = car.offRoad || car.brakes;
            const road = Math.min(0.31, speed * 0.009) * (rough ? 1.6 : 1);
            tyres(car.impact ? 0.46 : 0.61 + speed * 0.024, Math.max(road, 0.79 * car.impact));
        },
    };
}

export function sound(signal: AbortSignal) {
    let audio: Awaited<ReturnType<typeof motor>> | undefined;
    let context: AudioContext | undefined;
    let enabled = false;
    let paused = false;
    signal.addEventListener('abort', () => { void context?.close(); });
    return {
        get enabled() { return enabled; },
        async toggle() {
            // Losing focus can pause the game while the browser grants
            // audio access. Apply the current mute state after loading.
            enabled = !enabled;
            if (enabled) {
                try {
                    context ??= new AudioContext();
                    await context.resume();
                    signal.throwIfAborted();
                    audio ??= await motor(context, signal);
                } catch (error) {
                    enabled = false;
                    throw error;
                }
            }
            audio?.mute(!enabled || paused);
            return enabled;
        },
        pause(value: boolean) {
            paused = value;
            audio?.mute(!enabled || paused);
        },
        update(car: Car, throttle: boolean) {
            if (enabled) audio?.update(car, throttle);
        },
    };
}
