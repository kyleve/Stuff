import { onboard, vehicles } from './car/vehicles.ts';
import { changeVehicle, startAt, type RailMode } from './drive/placement.ts';
import { nextSwitch, throwSwitch } from './rail/journey.ts';
import { switchIndicator } from './hud/switch.ts';
import { garage } from './hud/garage.ts';
import { advance, parked } from './drive/car.ts';
import { doorAction, toggleDoors } from './drive/doors.ts';
import { doorButton } from './hud/doors.ts';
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
    let car = parked(home, 'opel');
    let railMode: RailMode = 'tracks';
    const showSwitch = switchIndicator();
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
    const showDoors = doorButton(doors);
    const navigate = radar(scene.elevation);
    const map = streetMap(moveTo);
    const engine = sound(signal);
    const toast = document.querySelector<HTMLOutputElement>('#toast')!;
    const audio = document.querySelector<HTMLButtonElement>('#audio')!;
    const fullscreen = document.querySelector<HTMLButtonElement>('#fullscreen')!;
    const hints = document.querySelector('#hints')!;
    const pauseLayout = document.querySelector<HTMLElement>('.pause-layout')!;
    const panel = document.querySelector<HTMLElement>('#conditions-panel')!;
    const chooser = document.querySelector<HTMLElement>('#garage')!;
    const sections = { map: pauseLayout, conditions: panel, garage: chooser };
    type Menu = keyof typeof sections;
    function showSection(section: Menu) {
        for (const [key, element] of Object.entries(sections)) element.hidden = key !== section;
    }
    const showVehicle = garage(canvas, vehicle => {
        const next = changeVehicle(car, vehicle, railMode);
        if (next !== car) {
            // A phone can run out of canvas memory while drawing decals.
            // Keep the current drive intact until the entire model is ready.
            try {
                scene.prepareVehicle(vehicle);
            } catch (error) {
                console.error(error);
                resume();
                message('Could not load the vehicle. Try switching again.');
                return;
            }
            car = next;
            scene.view.reset(car);
            showVehicle(vehicle);
            if (engine.enabled) void setSound(true, true);
        }
        resume();
    });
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
    let doorPrompt: number | undefined;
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
        showDoors(car);
        showSwitch(car);
        if (controls.throttle && doorAction(car) === 'close') {
            if (doorPrompt === undefined) {
                message('Close doors to drive');
                doorPrompt = timeout;
            }
        } else if (doorPrompt !== undefined) {
            if (doorPrompt === timeout) toast.hidden = true;
            doorPrompt = undefined;
        }
        engine.update(car, controls.throttle);
        if (!dashboard.hidden) {
            gauges(car);
            navigate(car);
            if (car.trip > 1) hints.classList.add('driven');
        }
        if (car.speed || controls.throttle || controls.brake || typeof car.doors !== 'string') settleSeconds = 0.8;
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
        showSection('map');
        if (preview) scene.resize();
        canvas.focus({ preventScroll: true });
        clock.resume(performance.now());
        showDoors(car);
        showSwitch(car);
        engine.pause(false);
        wake();
    }
    function openMenu(section: Menu) {
        const preview = section === 'conditions';
        clock.pause(performance.now());
        dashboard.hidden = false;
        toast.hidden = true;
        window.clearTimeout(wakeTimer);
        const resizing = preview || !panel.hidden;
        showSection(section);
        menu.setAttribute('aria-labelledby', section + '-title');
        if (!menu.open) menu.showModal();
        menu.scrollTop = 0;
        input.release();
        engine.pause(true);
        if (resizing) {
            scene.resize();
            requestFrame();
        }
        if (!chooser.hidden) {
            chooser.querySelector<HTMLButtonElement>('[aria-pressed="true"]')!.focus({ preventScroll: true });
        } else if (preview) {
            panel.querySelector<HTMLInputElement>('input:checked')!.focus({ preventScroll: true });
        } else {
            document.querySelector<HTMLElement>('#resume')!.focus({ preventScroll: true });
            map(car);
        }
    }
    function pause() {
        if (!menu.open) openMenu('map');
    }
    function toggle(section: Menu) {
        if (menu.open && !sections[section].hidden) resume();
        else openMenu(section);
    }
    function toggleMenu() { toggle('map'); }
    function toggleConditions() { toggle('conditions'); }
    function toggleGarage() { toggle('garage'); }
    function moveTo(pose: Pose) {
        input.release();
        engine.pause(true);
        car = startAt(pose, car.vehicle, railMode);
        scene.view.reset(car);
        engine.update(car, false);
        resume();
        message(locationName(car));
    }
    function reset() { moveTo(home); }
    function points(step: -1 | 1 | 'cycle') {
        if (!car.journey || menu.open) return;
        const half = vehicles[car.vehicle].length / 2;
        const { exits, index } = nextSwitch(car.journey, half);
        const by = step === 'cycle' ? (index === exits.length - 1 ? -index : 1) : step;
        throwSwitch(car.journey, half, by);
        showSwitch(car);
        wake();
    }
    function toggleRails() {
        if (car.vehicle === 'opel') return;
        railMode = car.journey ? 'free' : 'tracks';
        car = changeVehicle(car, car.vehicle, railMode);
        scene.view.reset(car);
        engine.update(car, false);
        resume();
        message(car.journey ? 'On rails · Choose a track with the arrows' : 'Free drive');
    }
    function camera() {
        message(scene.view.cycle() + ' view');
        wake();
    }
    function doors() {
        toggleDoors(car);
        showDoors(car);
        wake();
    }
    function ringBell() {
        if (onboard[car.vehicle] !== 'bell') return;
        if (!engine.enabled) void setSound(true);
        engine.ring();
    }
    function lamps() {
        const epoch = Date.now();
        const state = settings.toggleLights(clock.seconds(performance.now()), epoch);
        syncConditions(state, epoch);
        if (!menu.open) message(state.headlights ? 'Headlights on' : 'Headlights off');
        wake();
    }
    async function setSound(enabled: boolean, switching = false) {
        audio.disabled = true;
        const state = await engine.select(enabled ? car : undefined);
        if (!state || signal.aborted) return;
        audio.disabled = false;
        audio.setAttribute('aria-pressed', String(state === 'on'));
        if (!switching || state === 'unavailable') message('Sound ' + state);
        wake();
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
        Escape: pause, KeyP: toggleMenu, KeyM: toggleMenu, KeyT: toggleConditions, KeyG: toggleGarage, KeyR: reset,
        KeyH: lamps, KeyO: doors, KeyE: ringBell, KeyC: camera, KeyF: () => { void expand(); },
        KeyX: () => points('cycle'),
        KeyV: () => { dashboard.hidden = !dashboard.hidden; },
    }, points, wake, signal);

    fullscreen.hidden = !document.fullscreenEnabled;
    document.addEventListener('fullscreenchange', () => {
        fullscreen.setAttribute('aria-pressed', String(!!document.fullscreenElement));
    }, { signal });
    fullscreen.addEventListener('click', () => { void expand(); });
    // A second finger tapping while the throttle is down won't reliably
    // synthesize a click. Cancel its duplicate on ordinary single taps.
    function tapAction(id: string, action: () => void) {
        const button = document.querySelector<HTMLButtonElement>(id)!;
        button.addEventListener('click', action, { signal });
        button.addEventListener('touchend', event => {
            event.preventDefault();
            const touch = event.changedTouches[0];
            if (button.contains(document.elementFromPoint(touch.clientX, touch.clientY))) action();
        }, { passive: false, signal });
    }
    tapAction('#bell', ringBell);
    tapAction('#switch', () => points('cycle'));
    document.querySelector('#rail-mode')!.addEventListener('click', toggleRails, { signal });
    audio.addEventListener('click', () => { void setSound(!engine.enabled); });
    document.querySelector('#vehicle')!.addEventListener('click', toggleGarage);
    document.querySelector('#change-vehicle')!.addEventListener('click', toggleGarage);
    document.querySelector('#close-garage')!.addEventListener('click', resume);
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
        if (menu.open && !pauseLayout.hidden) map(car);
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
