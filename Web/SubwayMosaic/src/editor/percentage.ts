// A draft restore can change the slider without an input event. Update
// the filled track and its readout together when displaying the draft.
export function showPercentage(range: HTMLInputElement) {
    const percent = range.value + '%';
    range.style.setProperty('--level', percent);
    const output = document.querySelector<HTMLOutputElement>('output[for="' + range.id + '"]')!;
    if (output.value !== percent) output.value = percent;
}
