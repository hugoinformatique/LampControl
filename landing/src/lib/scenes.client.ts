import { SCENES, type SceneId } from './light.ts';

const beams = [...document.querySelectorAll<HTMLElement>('[data-hero] .beam')];
const pop = document.querySelector<HTMLElement>('.pop');
const rows = [...document.querySelectorAll<HTMLElement>('[data-lamp]')];
const niches = document.querySelector<HTMLElement>('.niches');

function paint(i: number, on: boolean, level: number, color?: string) {
  const row = rows[i];
  const toggle = row.querySelector<HTMLInputElement>('[type=checkbox]')!;
  const range = row.querySelector<HTMLInputElement>('[type=range]')!;
  toggle.checked = on;
  range.value = String(level);
  row.classList.toggle('off', !on);
  row.querySelector('small')!.textContent = (on ? pop!.dataset.on : pop!.dataset.off) ?? '';
  row.style.setProperty('--b', String(level / 100));
  beams[i].style.setProperty('--b', on ? String(level / 100) : '0');
  if (color) for (const el of [row, beams[i]]) el.style.setProperty('--c', color);
}

function apply(id: SceneId | 'off') {
  const scene = SCENES.find((s) => s.id === id);
  rows.forEach((row, i) => {
    const level = Number(row.querySelector<HTMLInputElement>('[type=range]')!.value);
    if (scene) paint(i, true, Math.round(scene.level * 100), scene.color);
    else paint(i, false, level);
  });
  if (!niches) return;
  niches.classList.add('played');
  for (const b of niches.querySelectorAll('button')) b.setAttribute('aria-pressed', String(b.dataset.scene === id));
}

rows.forEach((row, i) => {
  row.addEventListener('input', (e) => {
    const input = e.target as HTMLInputElement;
    const level = Number(row.querySelector<HTMLInputElement>('[type=range]')!.value);
    // Comme dans l'app, régler la luminosité rallume la lampe.
    paint(i, input.type === 'range' ? true : input.checked, level);
  });
});

for (const b of document.querySelectorAll<HTMLButtonElement>('button[data-scene]'))
  b.addEventListener('click', () => apply(b.dataset.scene as SceneId | 'off'));

// Mêmes touches que l'app : ⌥0 éteint tout, ⌥1 à ⌥4 lancent les ambiances.
addEventListener('keydown', (e) => {
  if (!e.altKey || e.ctrlKey || e.metaKey || e.shiftKey || e.repeat) return;
  const digit = /^Digit([0-4])$/.exec(e.code)?.[1];
  if (!digit) return;
  e.preventDefault();
  apply(digit === '0' ? 'off' : SCENES.find((s) => s.key === digit)!.id);
});
