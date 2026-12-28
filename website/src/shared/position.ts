/**
 * Keeps the reader's place when the page changes shape (rotating a phone, resizing a window):
 * the section they were in, and inside the story, the step they were on.
 */
interface Place {
  id: string;
  at: number;
  step?: number;
}

const sections = () => [...document.querySelectorAll<HTMLElement>('main > section, .closing')];
const steps = () => [...document.querySelectorAll<HTMLElement>('.story .step')];

/** Scroll range of the pinned story; phones start the story a little before it reaches the top. */
function range(story: HTMLElement): [number, number] {
  const top = story.getBoundingClientRect().top + window.scrollY;
  const lead = window.matchMedia('(min-width: 900px)').matches ? 0 : window.innerHeight * 0.45;
  return [top - lead, top + story.offsetHeight - window.innerHeight];
}

let place: Place = { id: '', at: 0 };
/** Where the last restore left the page: until the reader scrolls on, the step stays exactly that one. */
let landed: { y: number; step: number } | undefined;

function remember(): void {
  const all = sections();
  const section = [...all].reverse().find((s) => s.getBoundingClientRect().top <= window.innerHeight * 0.4) ?? all[0]!;
  const id = section.className.split(' ')[0]!;
  place = { id, at: -section.getBoundingClientRect().top / section.offsetHeight };
  if (id !== 'story') return;
  if (landed && Math.abs(window.scrollY - landed.y) < 60) {
    place.step = landed.step;
    return;
  }
  if (section.classList.contains('is-live')) {
    const [start, end] = range(section);
    place.step = Math.min(4, Math.max(0, Math.floor(((window.scrollY - start) / (end - start)) * 5)));
  } else {
    place.step = Math.max(0, steps().filter((s) => s.getBoundingClientRect().top <= window.innerHeight * 0.4).length - 1);
  }
}

function restore(saved: Place): void {
  const section = saved.id ? document.querySelector<HTMLElement>(`.${saved.id}`) : null;
  if (!section || (saved.id === 'hero' && saved.at < 0.2)) return;
  let top = section.getBoundingClientRect().top + window.scrollY + saved.at * section.offsetHeight;
  if (saved.step !== undefined) {
    if (section.classList.contains('is-live')) {
      const [start, end] = range(section);
      top = start + ((saved.step + 0.75) / 5) * (end - start);
    } else {
      top = steps()[saved.step]!.getBoundingClientRect().top + window.scrollY - 80;
    }
  }
  window.scrollTo({ top, behavior: 'instant' });
  landed = saved.step === undefined ? undefined : { y: window.scrollY, step: saved.step };
}

let ticking = false;
window.addEventListener(
  'scroll',
  () => {
    if (ticking) return;
    ticking = true;
    requestAnimationFrame(() => {
      ticking = false;
      remember();
    });
  },
  { passive: true },
);

/** Take the place now (before anything moves); the returned function puts the reader back. */
export function holdPlace(): () => void {
  const saved = { ...place };
  return () => restore(saved);
}
