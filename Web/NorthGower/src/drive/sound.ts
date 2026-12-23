import { transmission, type Car } from './car.ts';

// Four unevenly weighted firings per two revolutions give the exhaust a
// low pulse at idle. A separate filtered noise source follows the road speed.
function motor(context: AudioContext) {
    const harmonics = new Float32Array(56);
    const phase = new Float32Array(56);
    for (let n = 1; n < harmonics.length; n++) {
        const strength = (n % 4 === 0 ? 1 : n % 2 === 0 ? 0.36 : 0.125) * Math.exp(-n / 22);
        harmonics[n] = strength * Math.sin(n * n * 0.021);
        phase[n] = strength * Math.cos(n * n * 0.021);
    }
    const output = context.createGain();
    output.gain.value = 0;
    output.connect(context.destination);
    const engine = context.createOscillator();
    engine.setPeriodicWave(context.createPeriodicWave(harmonics, phase));
    const rumble = context.createGain();
    const exhaust = context.createBiquadFilter();
    exhaust.type = 'lowpass';
    engine.connect(exhaust).connect(rumble).connect(output);
    engine.start();

    const buffer = context.createBuffer(1, context.sampleRate * 2, context.sampleRate);
    const samples = buffer.getChannelData(0);
    for (let i = 0; i < samples.length; i++) samples[i] = Math.random() * 2 - 1;
    const noise = context.createBufferSource();
    noise.buffer = buffer;
    noise.loop = true;
    const tyres = context.createGain();
    const surface = context.createBiquadFilter();
    surface.type = 'bandpass';
    noise.connect(surface).connect(tyres).connect(output);
    noise.start();

    return {
        mute(muted: boolean) {
            output.gain.setTargetAtTime(muted ? 0 : 0.32, context.currentTime, 0.032);
        },
        update(car: Car, throttle: boolean) {
            const { rpm } = transmission(car.speed);
            const now = context.currentTime;
            const revs = rpm + (throttle ? 430 : 0) + 18 * Math.sin(now * 13);
            engine.frequency.setTargetAtTime(revs / 120, now, 0.085);
            exhaust.frequency.setTargetAtTime(260 + revs / 9 + (throttle ? 480 : 0), now, 0.06);
            rumble.gain.setTargetAtTime(throttle ? 0.93 : 0.37, now, 0.085);
            surface.frequency.setTargetAtTime(car.impact > 0 ? 177 : car.offRoad ? 540 : 1160, now, 0.033);
            const friction = (car.offRoad || car.brakes ? 0.048 : 0.012) * Math.abs(car.speed);
            tyres.gain.setTargetAtTime(Math.min(0.56, friction) + 1.9 * car.impact, now, 0.038);
        },
    };
}

export function sound() {
    let audio: ReturnType<typeof motor> | undefined;
    let context: AudioContext | undefined;
    let enabled = false;
    let paused = false;
    return {
        get enabled() { return enabled; },
        async toggle() {
            context ??= new AudioContext();
            audio ??= motor(context);
            // Losing focus can pause the game while the browser is still granting
            // audio access. Record the request first and apply the current mute state last.
            enabled = !enabled;
            if (enabled) {
                try {
                    await context.resume();
                } catch (error) {
                    enabled = false;
                    throw error;
                }
            }
            audio.mute(!enabled || paused);
            return enabled;
        },
        pause(value: boolean) {
            paused = value;
            audio?.mute(!enabled || paused);
        },
        update(car: Car, throttle: boolean) {
            if (enabled) audio?.update(car, throttle);
        },
        dispose() {
            enabled = false;
            audio?.mute(true);
            void context?.close();
        },
    };
}
