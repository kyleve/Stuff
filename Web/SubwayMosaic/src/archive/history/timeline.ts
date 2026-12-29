import { byId } from '../../rendering/painting.ts';
import { coverage } from '../index.ts';
import type { Network } from '../network.ts';
import { carAt, carGraphic } from './fleet.ts';
import { railway } from './railway.ts';
import { firstYear, today, type DateMark } from './sections.ts';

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

export function timeline(present: Network, change: (action: 'date' | 'fit') => void) {
    const root = byId('archive');
    const toggle = byId('history-toggle');
    const panel = byId('subway-history');
    const fleet = byId('history-fleet');
    const range = byId<HTMLInputElement>('history-range');
    const track = byId('history-track');
    const play = byId('history-play');
    const next = byId('history-next');
    const previous = byId('history-previous');
    const todayButton = byId('history-today');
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
        const tick = year === firstYear ? 0 : tickFor(year);
        mark.textContent = year === today ? 'Today' : String(year);
        mark.dataset.tick = String(tick);
        mark.style.left = 100 * tick / lastTick + '%';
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

    function pausePlayback() {
        if (timer === undefined) return;
        window.clearInterval(timer);
        timer = undefined;
        playing(false);
    }

    // A captured pointer can keep sending moves after Escape or a
    // switch to the phone list. End the gesture even if playback is off.
    function pause() {
        track.onpointermove = null;
        pausePlayback();
    }

    function seek(tick: number, action: 'date' | 'fit' = 'date') {
        if (tick === lastTick) pausePlayback();
        range.valueAsNumber = tick;
        panel.style.setProperty('--distance', String(tick / lastTick));
        previous.ariaDisabled = String(tick === 0);
        next.ariaDisabled = todayButton.ariaDisabled = String(tick === lastTick);
        const date = tick === 0 ? 'opening' : firstYear + tick - 1;
        const name = carFor(date === 'opening' ? firstYear : date);
        dates.textContent = caption(date);
        const network = (at ??= railway(present))(date);
        if (network !== scene || action === 'fit') {
            scene = network;
            root.toggleAttribute('data-past', scene.historical);
            count = scene.historical ? new Set([...scene.platforms.values()].map(p => p.station.id)).size : coverage.total;
            byId('history-stations').textContent = count + ' stations';
        }
        range.ariaValueText = `${caption(date)}, ${count} stations, ${name}`;
        change(action);
    }

    function close() {
        pause();
        panel.hidden = true;
        toggle.setAttribute('aria-expanded', 'false');
        root.removeAttribute('data-past');
        scene = present;
    }

    function open(tick: number) {
        pause();
        panel.hidden = false;
        toggle.setAttribute('aria-expanded', 'true');
        seek(tick, 'fit');
    }

    toggle.onclick = () => {
        if (panel.hidden) return open(0);
        close();
        change('fit');
    };
    play.onclick = () => {
        if (timer !== undefined) return pause();
        track.onpointermove = null;
        if (range.valueAsNumber === lastTick) seek(0);
        playing(true);
        timer = window.setInterval(() => {
            if (!dialog.open || document.hidden) return pause();
            seek(range.valueAsNumber + 1);
        }, 440);
    };
    function scrub(tick: number) {
        if (tick < 0 || tick > lastTick) return;
        pause();
        seek(tick);
    }
    // Keep native range semantics and keyboard input. A browser centers
    // a slider thumb on the pointer, which would jump decades when a
    // rider grabs the car by a door. Use the initial grip for the drag.
    track.onpointerdown = event => {
        if (event.button !== 0 || !event.isPrimary) return;
        pause();
        event.preventDefault();
        const step = (track.clientWidth - fleet.clientWidth) / lastTick;
        const origin = track.getBoundingClientRect().left + fleet.clientWidth / 2;
        const mark = event.target instanceof HTMLElement ? event.target.dataset.tick : undefined;
        const start = mark ? Number(mark) : event.target === fleet ? range.valueAsNumber : (event.clientX - origin) / step;
        function moveTo(value: number) {
            const tick = Math.min(lastTick, Math.max(0, Math.round(value)));
            if (tick !== range.valueAsNumber) seek(tick);
        }
        range.focus({ preventScroll: true });
        track.setPointerCapture(event.pointerId);
        moveTo(start);
        track.onpointermove = move => {
            if (move.pointerId === event.pointerId && dialog.open) moveTo(start + (move.clientX - event.clientX) / step);
        };
    };
    track.onlostpointercapture = () => { track.onpointermove = null; };
    range.oninput = () => scrub(range.valueAsNumber);
    previous.onclick = () => scrub(range.valueAsNumber - 1);
    next.onclick = () => scrub(range.valueAsNumber + 1);
    todayButton.onclick = () => {
        if (range.valueAsNumber !== lastTick) scrub(lastTick);
    };
    document.addEventListener('visibilitychange', () => { if (document.hidden) pause(); });

    return {
        get scene() { return scene; },
        get year() { return panel.hidden ? today : firstYear + Math.max(0, range.valueAsNumber - 1); },
        showYear(year: number) {
            open(tickFor(year));
            range.focus();
        },
        pause, close,
    };
}
