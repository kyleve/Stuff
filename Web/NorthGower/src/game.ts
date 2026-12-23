import { advance, parked } from './drive/car.ts';
import { driverInput } from './drive/input.ts';
import { sound } from './drive/sound.ts';
import { instruments } from './hud/dial.ts';
import { radar, streetMap } from './hud/map.ts';
import { createScene } from './scene.ts';
import { blocked } from './world/neighbourhood.ts';
import { home, nearestRoad, type Pose } from './world/roads.ts';

const canvas = document.querySelector<HTMLCanvasElement>('#view')!;
const dashboard = document.querySelector<HTMLElement>('#dashboard')!;
const menu = document.querySelector<HTMLDialogElement>('#menu')!;
const loading = document.querySelector<HTMLElement>('#loading')!;
const retry = document.querySelector<HTMLButtonElement>('#retry')!;
retry.addEventListener('click', () => location.reload());

function unavailable(reason: string) {
    menu.close();
    dashboard.hidden = true;
    loading.hidden = false;
    loading.querySelector<HTMLElement>('.spinner')!.hidden = true;
    document.querySelector('#status')!.textContent = reason;
    retry.hidden = false;
}

async function drive() {
    const [scene] = await Promise.all([createScene(canvas), document.fonts.load('600 16px Barlow')]);
    const gauges = instruments();
    const navigate = radar();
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
    let settle = 0;
    let frame = 0;

    function message(text: string) {
        toast.textContent = text;
        toast.hidden = false;
        window.clearTimeout(timeout);
        timeout = window.setTimeout(() => { toast.hidden = true; }, 1800);
    }

    // Keep animating while the car or its switches move, then let the GPU rest.
    function wake() {
        settle = performance.now() + 800;
        if (!frame && !menu.open) frame = requestAnimationFrame(draw);
    }
    function draw(now: number) {
        frame = 0;
        if (menu.open) return;
        const dt = previous ? Math.min(0.15, (now - previous) / 1000) : 0;
        previous = now;
        const controls = input.read();
        advance(car, controls, dt, blocked);
        scene.render(car, dt, controls.backwards, headlights);
        engine.update(car, controls.throttle);
        if (!dashboard.hidden) {
            gauges(car);
            navigate(car);
            if (car.trip > 1) hints.classList.add('driven');
        }
        if (car.speed || controls.throttle || controls.brake) settle = now + 800;
        if (now < settle) frame = requestAnimationFrame(draw);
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
        scene.view.reset();
        resume();
        message(nearestRoad(car).road.name);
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
        try {
            const enabled = await engine.toggle();
            engine.pause(menu.open);
            audio.setAttribute('aria-pressed', String(enabled));
            message(enabled ? 'Sound on' : 'Sound off');
            wake();
        } catch {
            message('Sound unavailable');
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
    }, wake);

    fullscreen.hidden = !document.fullscreenEnabled;
    document.addEventListener('fullscreenchange', () => {
        fullscreen.setAttribute('aria-pressed', String(!!document.fullscreenElement));
    });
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
    });
    function interrupt() {
        input.release();
        if (car.speed || audio.getAttribute('aria-pressed') === 'true') pause();
    }
    window.addEventListener('blur', interrupt);
    document.addEventListener('visibilitychange', () => {
        if (document.hidden) interrupt();
    });
    window.addEventListener('pagehide', event => {
        if (!event.persisted) engine.dispose();
    });
    canvas.addEventListener('webglcontextlost', () => {
        cancelAnimationFrame(frame);
        engine.pause(true);
        unavailable('The graphics connection was lost. Reload to drive again.');
    });
    dashboard.hidden = false;
    draw(performance.now());
    canvas.dataset.ready = 'yes';
    loading.hidden = true;
}

void drive().catch((error: unknown) => {
    console.error(error);
    unavailable('Could not load North Gower. Check your connection and enable WebGL 2 in your browser.');
});
