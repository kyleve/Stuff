import { advance, parked } from './drive/car.ts';
import { driverInput } from './drive/input.ts';
import { sound } from './drive/sound.ts';
import { instruments } from './hud/dial.ts';
import { radar, streetMap } from './hud/map.ts';
import { createScene } from './scene.ts';
import { blocked } from './world/neighbourhood.ts';
import { locationName } from './world/parking.ts';
import { home, type Pose } from './world/roads.ts';

const canvas = document.querySelector<HTMLCanvasElement>('#view')!;
const dashboard = document.querySelector<HTMLElement>('#dashboard')!;
const menu = document.querySelector<HTMLDialogElement>('#menu')!;
const loading = document.querySelector<HTMLElement>('#loading')!;
const retry = document.querySelector<HTMLButtonElement>('#retry')!;
const session = new AbortController();
const { signal } = session;
retry.addEventListener('click', () => location.reload());

function unavailable(reason: string) {
    if (signal.aborted) return;
    session.abort();
    menu.close();
    canvas.hidden = true;
    dashboard.hidden = true;
    loading.hidden = false;
    loading.querySelector<HTMLElement>('.spinner')!.hidden = true;
    document.querySelector('#status')!.textContent = reason;
    retry.hidden = false;
}

async function drive() {
    const [scene] = await Promise.all([createScene(canvas), document.fonts.load('600 16px Barlow')]);
    if (signal.aborted) return;
    const road = { blocked, elevation: scene.elevation };
    const gauges = instruments();
    const navigate = radar(scene.elevation);
    const map = streetMap(moveTo);
    const engine = sound();
    const toast = document.querySelector<HTMLOutputElement>('#toast')!;
    const audio = document.querySelector<HTMLButtonElement>('#audio')!;
    const fullscreen = document.querySelector<HTMLButtonElement>('#fullscreen')!;
    const hints = document.querySelector('#hints')!;
    let car = parked(home);
    let headlights = false;
    let timeout = 0;
    let previous = 0;
    let seconds = 0;
    let signalTimer = 0;
    let settleSeconds = 0;
    let frame = 0;

    function message(text: string) {
        toast.textContent = text;
        toast.hidden = false;
        window.clearTimeout(timeout);
        timeout = window.setTimeout(() => { toast.hidden = true; }, 1800);
    }

    // Use the same capped time as the lamp and suspension animations. A long
    // background frame must not leave a parked car with its lamps halfway open.
    function requestFrame() {
        if (!frame && !menu.open && !signal.aborted) frame = requestAnimationFrame(draw);
    }
    function wake() {
        settleSeconds = 0.8;
        requestFrame();
    }
    function draw(now: number) {
        frame = 0;
        if (menu.open) return;
        // While parked, only the signals advance. Never give the car
        // the time spent waiting for a light when a key wakes the view.
        const elapsed = previous ? Math.max(0, (now - previous) / 1000) : 0;
        const dt = signalTimer ? 0 : Math.min(0.15, elapsed);
        window.clearTimeout(signalTimer);
        signalTimer = 0;
        previous = now;
        seconds += elapsed;
        const controls = input.read();
        advance(car, controls, dt, road);
        const nextSignal = scene.render(car, dt, controls.backwards, headlights, seconds);
        engine.update(car, controls.throttle);
        if (!dashboard.hidden) {
            gauges(car);
            navigate(car);
            if (car.trip > 1) hints.classList.add('driven');
        }
        if (car.speed || controls.throttle || controls.brake) settleSeconds = 0.8;
        else settleSeconds -= dt;
        if (settleSeconds > 0) requestFrame();
        else if (nextSignal !== undefined) signalTimer = window.setTimeout(requestFrame, Math.ceil(nextSignal * 1000));
        else previous = 0;
    }

    function resume() {
        menu.close();
        canvas.focus({ preventScroll: true });
        previous = 0;
        engine.pause(false);
        wake();
    }
    function pause() {
        if (menu.open) return;
        dashboard.hidden = false;
        toast.hidden = true;
        window.clearTimeout(signalTimer);
        menu.showModal();
        menu.scrollTop = 0;
        input.release();
        engine.pause(true);
        map(car);
    }
    function toggleMenu() {
        if (menu.open) resume();
        else pause();
    }
    function moveTo(pose: Pose) {
        input.release();
        car = parked(pose);
        scene.view.reset(pose);
        resume();
        message(locationName(car));
    }
    function reset() { moveTo(home); }
    function camera() {
        message(scene.view.cycle() + ' view');
        wake();
    }
    function lamps() {
        headlights = !headlights;
        document.querySelector('#headlights')!.setAttribute('aria-pressed', String(headlights));
        document.querySelector('#lamp-state')!.textContent = headlights ? 'On' : 'Off';
        document.querySelector<HTMLElement>('#beams')!.hidden = !headlights;
        if (!menu.open) message(headlights ? 'Headlights on' : 'Headlights off');
        wake();
    }
    async function toggleSound() {
        audio.disabled = true;
        try {
            const enabled = await engine.toggle();
            if (signal.aborted) return;
            audio.setAttribute('aria-pressed', String(enabled));
            message(enabled ? 'Sound on' : 'Sound off');
            wake();
        } catch {
            if (!signal.aborted) message('Sound unavailable');
        } finally {
            audio.disabled = false;
        }
    }
    async function expand() {
        try {
            if (document.fullscreenElement) await document.exitFullscreen();
            else await document.documentElement.requestFullscreen();
        } catch {
            message('Full screen unavailable');
        }
    }
    const input = driverInput(canvas, scene.view, menu, {
        Escape: pause, KeyP: toggleMenu, KeyM: toggleMenu, KeyR: reset,
        KeyH: lamps, KeyC: camera, KeyF: () => { void expand(); },
        KeyV: () => { dashboard.hidden = !dashboard.hidden; },
    }, wake, signal);

    fullscreen.hidden = !document.fullscreenEnabled;
    document.addEventListener('fullscreenchange', () => {
        fullscreen.setAttribute('aria-pressed', String(!!document.fullscreenElement));
    }, { signal });
    fullscreen.addEventListener('click', () => { void expand(); });
    audio.addEventListener('click', () => { void toggleSound(); });
    document.querySelector('#camera')!.addEventListener('click', camera);
    document.querySelector('#location')!.addEventListener('click', pause);
    document.querySelector('#pause')!.addEventListener('click', pause);
    document.querySelector('#resume')!.addEventListener('click', resume);
    document.querySelector('#close')!.addEventListener('click', resume);
    document.querySelector('#reset')!.addEventListener('click', reset);
    document.querySelector('#headlights')!.addEventListener('click', lamps);
    dashboard.addEventListener('click', event => {
        if (event.detail > 0 && !menu.open) canvas.focus({ preventScroll: true });
    });
    menu.addEventListener('cancel', event => {
        event.preventDefault();
        resume();
    });
    window.addEventListener('resize', () => {
        scene.resize();
        if (menu.open) map(car);
        wake();
    }, { signal });
    function interrupt() {
        input.release();
        if (car.speed || engine.enabled) pause();
    }
    window.addEventListener('blur', interrupt, { signal });
    document.addEventListener('visibilitychange', () => {
        if (document.hidden) interrupt();
    }, { signal });
    window.addEventListener('pagehide', event => {
        if (!event.persisted) session.abort();
    }, { signal });
    signal.addEventListener('abort', () => {
        cancelAnimationFrame(frame);
        window.clearTimeout(signalTimer);
        window.clearTimeout(timeout);
        engine.dispose();
    });
    dashboard.hidden = false;
    draw(performance.now());
    loading.hidden = true;
}

canvas.addEventListener('webglcontextlost', () => {
    unavailable('The graphics connection was lost. Reload to drive again.');
});
void drive().catch((error: unknown) => {
    console.error(error);
    unavailable('Could not load North Gower. Check your connection and enable WebGL 2 in your browser.');
});
