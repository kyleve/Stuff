import { byId } from '../../rendering/painting.ts';
import type { Network } from '../network.ts';
import { carAt, carGraphic } from './fleet.ts';
import { railway } from './railway.ts';
import { today, type DateMark } from './sections.ts';

const firstYear = 1904;
const lastTick = today - firstYear + 1;
const tickFor = (year: number) => year - firstYear + 1;

function caption(date: DateMark) {
    if (date === 'opening') return 'Oct 27, 1904';
    if (date === firstYear) return 'Dec 1904';
    if (date === today) return 'Today';
    return String(date);
}

function drawing(car: ReturnType<typeof carAt>) {
    return 'data:image/svg+xml;charset=utf-8,' + encodeURIComponent(carGraphic(car));
}

export function timeline(present: Network, change: (fit: boolean) => void) {
    const root = byId('archive');
    const toggle = byId('history-toggle');
    const panel = byId('subway-history');
    const fleet = byId('history-fleet');
    const range = byId<HTMLInputElement>('history-range');
    const play = byId('history-play');
    const next = byId('history-next');
    const previous = byId('history-previous');
    const years = byId('history-years');
    const dates = byId('history-date');
    const dialog = root.closest('dialog')!;
    const cars = new Map<number, HTMLImageElement>();
    let at: ReturnType<typeof railway> | undefined;
    let scene = present;
    let timer: number | undefined;
    let train: HTMLImageElement | undefined;
    let count = 0;
    toggle.querySelector('img')!.src = drawing(carAt(1984));
    range.max = String(lastTick);

    for (const year of [firstYear, 1920, 1940, 1960, 1980, 2000, today]) {
        const mark = document.createElement('span');
        mark.textContent = year === today ? 'Today' : String(year);
        mark.style.left = (year === firstYear ? 0 : 100 * tickFor(year) / lastTick) + '%';
        years.append(mark);
    }

    function carFor(year: number) {
        const car = carAt(year);
        let image = cars.get(car.year);
        if (!image) {
            image = document.createElement('img');
            image.alt = '';
            image.draggable = false;
            image.src = drawing(car);
            image.style.width = 100 * car.width / 292 + '%';
            cars.set(car.year, image);
            fleet.append(image);
        }
        if (train !== image) {
            train?.classList.remove('running');
            image.classList.add('running');
            train = image;
            byId('history-car').textContent = car.name;
        }
        return car.name;
    }

    function playing(active: boolean) {
        const label = active ? 'Pause subway history' : 'Play subway history';
        play.ariaLabel = play.title = label;
        play.classList.toggle('playing', active);
        byId('archive-count').ariaLive = byId('archive-name').ariaLive = active ? 'off' : 'polite';
    }

    function pause() {
        if (timer === undefined) return;
        window.clearInterval(timer);
        timer = undefined;
        playing(false);
    }

    function seek(tick: number, fit = false) {
        if (tick < 0 || tick > lastTick) return;
        if (tick === lastTick) pause();
        range.valueAsNumber = tick;
        panel.style.setProperty('--distance', String(tick / lastTick));
        previous.ariaDisabled = String(tick === 0);
        next.ariaDisabled = String(tick === lastTick);
        const date = tick === 0 ? 'opening' : firstYear + tick - 1;
        const name = carFor(date === 'opening' ? firstYear : date);
        dates.textContent = caption(date);
        const network = (at ??= railway(present))(date);
        if (network !== scene || fit) {
            scene = network;
            root.toggleAttribute('data-past', scene.historical);
            count = new Set([...scene.platforms.values()].map(p => p.station.id).filter(id => scene.historical || id > 0)).size;
            byId('history-stations').textContent = count + ' stations';
            change(fit);
        }
        range.ariaValueText = `${caption(date)}, ${count} stations, ${name}`;
    }

    function close() {
        pause();
        panel.hidden = true;
        toggle.setAttribute('aria-expanded', 'false');
        root.removeAttribute('data-past');
        scene = present;
    }

    toggle.onclick = () => {
        if (!panel.hidden) {
            close();
            change(true);
            return;
        }
        panel.hidden = false;
        toggle.setAttribute('aria-expanded', 'true');
        seek(0, true);
    };
    play.onclick = () => {
        if (timer !== undefined) return pause();
        if (range.valueAsNumber === lastTick) seek(0);
        playing(true);
        timer = window.setInterval(() => {
            if (!dialog.open || document.hidden) return pause();
            seek(range.valueAsNumber + 1);
        }, 440);
    };
    function scrub(tick: number) {
        pause();
        seek(tick);
    }
    // A browser moves the center of a native thumb to the pointer.
    // Grabbing a coach at the door would jump several decades. Keep
    // the point the rider grabbed under their finger throughout a drag.
    range.onpointerdown = pause;
    fleet.onpointerdown = event => {
        if (event.button !== 0 || !event.isPrimary) return;
        pause();
        event.preventDefault();
        const start = range.valueAsNumber;
        const step = (range.clientWidth - fleet.clientWidth) / lastTick;
        range.focus({ preventScroll: true });
        fleet.setPointerCapture(event.pointerId);
        fleet.onpointermove = move => {
            if (move.pointerId !== event.pointerId) return;
            const delta = Math.round((move.clientX - event.clientX) / step);
            const tick = Math.min(lastTick, Math.max(0, start + delta));
            if (tick !== range.valueAsNumber) seek(tick);
        };
    };
    fleet.onlostpointercapture = () => { fleet.onpointermove = null; };
    range.oninput = () => scrub(range.valueAsNumber);
    previous.onclick = () => scrub(range.valueAsNumber - 1);
    next.onclick = () => scrub(range.valueAsNumber + 1);
    byId('history-today').onclick = () => scrub(lastTick);
    document.addEventListener('visibilitychange', () => { if (document.hidden) pause(); });

    return {
        get scene() { return scene; },
        pause, close,
    };
}
