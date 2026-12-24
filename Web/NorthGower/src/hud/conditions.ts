import { times, weatherTypes, type Conditions, type Time, type Weather } from '../drive/conditions.ts';
import { villageTime } from '../world/sun.ts';

function choices<T extends string>(name: string, labels: Record<T, string>, select: (value: T) => void) {
    for (const key in labels) {
        const option = document.querySelector<HTMLInputElement>('input[name="' + name + '"][value="' + key + '"]')!;
        // Selecting Sunset drive again replays it after nightfall.
        option.addEventListener('click', () => select(key));
    }
}

export function conditionControls({ selectTime, selectWeather }: {
    selectTime: (time: Time) => void;
    selectWeather: (weather: Weather) => void;
}) {
    const clock = document.querySelector<HTMLElement>('#local-time')!;
    const time = document.querySelector<HTMLElement>('#time')!;
    const headlights = document.querySelector('#headlights')!;
    const state = document.querySelector('#lamp-state')!;
    const beams = document.querySelector<HTMLElement>('#beams')!;
    const instruments = document.querySelector<HTMLElement>('#instruments')!;
    choices('time', times, selectTime);
    choices('weather', weatherTypes, selectWeather);
    let minute = -1;
    let preset: Time | undefined;

    return function sync(c: Conditions, epoch: number) {
        const now = Math.floor(epoch / 60000);
        if (now !== minute || c.time !== preset) {
            minute = now;
            preset = c.time;
            clock.textContent = villageTime(epoch);
            time.textContent = c.time === 'local' ? clock.textContent : times[c.time];
        }
        if (beams.hidden !== c.headlights) return false;
        beams.hidden = !c.headlights;
        instruments.classList.toggle('lit', c.headlights);
        headlights.setAttribute('aria-pressed', String(c.headlights));
        state.textContent = c.headlights ? 'On' : 'Off';
        return true;
    };
}
