import { advance, parked } from './drive/car.ts';
import { driveClock } from './drive/clock.ts';
import { driveConditions } from './drive/conditions.ts';
import { driverInput } from './drive/input.ts';
import { sound } from './drive/sound.ts';
import { conditionControls } from './hud/conditions.ts';
import { instruments } from './hud/dial.ts';
import { loadingScreen } from './hud/loading.ts';
import { radar, streetMap } from './hud/map.ts';
import { createScene } from './scene.ts';
import { blocked } from './world/neighbourhood.ts';
import { locationName } from './world/locations.ts';
import type { Pose } from './world/roads.ts';
import { home } from './world/starts.ts';

const canvas = document.querySelector<HTMLCanvasElement>('#view')!;
const dashboard = document.querySelector<HTMLElement>('#dashboard')!;
const menu = document.querySelector<HTMLDialogElement>('#menu')!;
const session = new AbortController();
const { signal } = session;
const loading = loadingScreen(signal);

function unavailable(reason: string) {
    if (signal.aborted) return;
    session.abort();
    menu.close();
    canvas.hidden = true;
    dashboard.hidden = true;
    loading.fail(reason);
}

async function drive() {
    await loading.stage('files');
    let car = parked(home);
    const settings = driveConditions();
    const [scene] = await Promise.all([
        createScene(canvas, car, settings.sample(0, Date.now()), loading),
        document.fonts.load('600 16px Barlow'),
    ]);
    await loading.stage('view');
    // The phone can rotate during the last loading frame.
    scene.resize();
    const road = { blocked, elevation: scene.elevation };
    const gauges = instruments();
    const navigate = radar(scene.elevation);
    const map = streetMap(moveTo);
    const engine = sound(signal);
    const toast = document.querySelector<HTMLOutputElement>('#toast')!;
    const audio = document.querySelector<HTMLButtonElement>('#audio')!;
    const fullscreen = document.querySelector<HTMLButtonElement>('#fullscreen')!;
    const hints = document.querySelector('#hints')!;
    const pauseLayout = document.querySelector<HTMLElement>('.pause-layout')!;
    const panel = document.querySelector<HTMLElement>('#conditions-panel')!;
    let timeout = 0;
    const clock = driveClock(performance.now());
    let wakeTimer = 0;
    let settleSeconds = 0;
    let frame = 0;
    const syncConditions = conditionControls({
        selectTime(time) {
            settings.setTime(time, clock.seconds(performance.now()));
            requestFrame();
        },
        selectSeason(season) {
            settings.setSeason(season);
            requestFrame();
        },
        selectWeather(weather) {
            settings.setWeather(weather);
            requestFrame();
        },
    });

    function message(text: string) {
        toast.textContent = text;
        toast.hidden = false;
        window.clearTimeout(timeout);
        timeout = window.setTimeout(() => { toast.hidden = true; }, 1800);
    }

    // Use the same capped time as the lamp and suspension animations. A long
    // background frame must not leave a parked car with its lamps halfway open.
    function requestFrame() {
        if (!frame && !document.hidden && !signal.aborted) frame = requestAnimationFrame(draw);
    }
    function wake() {
        settleSeconds = 0.8;
        requestFrame();
    }
    function draw(now: number) {
        frame = 0;
        // Resizing the canvas clears its pixels. Draw a frozen frame behind
        // the map too when rotating or leaving the smaller conditions preview.
        const paused = menu.open;
        const { dt, seconds } = clock.frame(now);
        window.clearTimeout(wakeTimer);
        wakeTimer = 0;
        const epoch = Date.now();
        const conditions = settings.sample(seconds, epoch);
        if (syncConditions(conditions, epoch)) settleSeconds = 0.8;
        const controls = input.read();
        if (!paused) advance(car, controls, dt, { ...road, grip: conditions.grip });
        const { next, cameraMoving, capturing } = scene.render(car, {
            dt: paused ? 0 : dt, seconds, conditions, preview: paused, backwards: controls.backwards,
        });
        if (paused) {
            if (panel.hidden) return;
            if (capturing) requestFrame();
            else wakeTimer = window.setTimeout(requestFrame, 60000 - epoch % 60000);
            return;
        }
        engine.update(car, controls.throttle);
        if (!dashboard.hidden) {
            gauges(car);
            navigate(car);
            if (car.trip > 1) hints.classList.add('driven');
        }
        if (car.speed || controls.throttle || controls.brake) settleSeconds = 0.8;
        else settleSeconds -= dt;
        if (settleSeconds > 0 || cameraMoving || capturing) requestFrame();
        else {
            clock.rest();
            if (Number.isFinite(next)) wakeTimer = window.setTimeout(requestFrame, Math.ceil(next * 1000));
        }
    }

    function resume() {
        const preview = !panel.hidden;
        menu.close();
        panel.hidden = true;
        pauseLayout.hidden = false;
        if (preview) scene.resize();
        canvas.focus({ preventScroll: true });
        clock.resume(performance.now());
        engine.pause(false);
        wake();
    }
    function openMenu(preview: boolean) {
        clock.pause(performance.now());
        dashboard.hidden = false;
        toast.hidden = true;
        window.clearTimeout(wakeTimer);
        const resizing = preview || !panel.hidden;
        pauseLayout.hidden = preview;
        panel.hidden = !preview;
        menu.setAttribute('aria-labelledby', preview ? 'conditions-title' : 'map-title');
        if (!menu.open) menu.showModal();
        menu.scrollTop = 0;
        input.release();
        engine.pause(true);
        if (resizing) {
            scene.resize();
            requestFrame();
        }
        if (preview) {
            panel.querySelector<HTMLInputElement>('input:checked')!.focus({ preventScroll: true });
        } else {
            document.querySelector<HTMLElement>('#resume')!.focus({ preventScroll: true });
            map(car);
        }
    }
    function pause() {
        if (!menu.open) openMenu(false);
    }
    function toggleMenu() {
        if (menu.open && panel.hidden) resume();
        else openMenu(false);
    }
    function toggleConditions() {
        if (menu.open && !panel.hidden) resume();
        else openMenu(true);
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
        const epoch = Date.now();
        const state = settings.toggleLights(clock.seconds(performance.now()), epoch);
        syncConditions(state, epoch);
        if (!menu.open) message(state.headlights ? 'Headlights on' : 'Headlights off');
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
        Escape: pause, KeyP: toggleMenu, KeyM: toggleMenu, KeyT: toggleConditions, KeyR: reset,
        KeyH: lamps, KeyC: camera, KeyF: () => { void expand(); },
        KeyV: () => { dashboard.hidden = !dashboard.hidden; },
    }, wake, signal);

    fullscreen.hidden = !document.fullscreenEnabled;
    document.addEventListener('fullscreenchange', () => {
        fullscreen.setAttribute('aria-pressed', String(!!document.fullscreenElement));
    }, { signal });
    fullscreen.addEventListener('click', () => { void expand(); });
    audio.addEventListener('click', () => { void toggleSound(); });
    document.querySelector('#conditions')!.addEventListener('click', toggleConditions);
    document.querySelector('#change-conditions')!.addEventListener('click', toggleConditions);
    document.querySelector('#close-conditions')!.addEventListener('click', resume);
    document.querySelector('#drive')!.addEventListener('click', resume);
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
        if (menu.open && panel.hidden) map(car);
        wake();
    }, { signal });
    function interrupt() {
        input.release();
        if (car.speed || engine.enabled) pause();
    }
    window.addEventListener('blur', interrupt, { signal });
    document.addEventListener('visibilitychange', () => {
        // An idle, silent car can still be partway through Sunset drive.
        // Suspend simulated time offscreen even when no map is needed.
        if (document.hidden) {
            interrupt();
            clock.pause(performance.now());
            window.clearTimeout(wakeTimer);
        } else {
            if (!menu.open) clock.resume(performance.now());
            wake();
        }
    }, { signal });
    window.addEventListener('pagehide', event => {
        if (!event.persisted) session.abort();
    }, { signal });
    signal.addEventListener('abort', () => {
        cancelAnimationFrame(frame);
        window.clearTimeout(wakeTimer);
        window.clearTimeout(timeout);
    });
    dashboard.hidden = false;
    draw(performance.now());
    if (!signal.aborted) loading.finish();
}

canvas.addEventListener('webglcontextlost', () => {
    unavailable('The graphics connection was lost. Reload to drive again.');
});
void drive().catch((error: unknown) => {
    if (signal.aborted) return;
    console.error(error);
    unavailable('Could not load North Gower. Check your connection and enable WebGL 2 in your browser.');
});
