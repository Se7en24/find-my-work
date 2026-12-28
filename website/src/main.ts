import { ScrollTrigger } from 'gsap/ScrollTrigger';
import { initMode } from './shared/mode';
import { holdPlace } from './shared/position';

/**
 * One page, two layouts: "One Day" at 900px and wider, "The Ticket" below.
 * CSS does the layout; only the matching layout's script is downloaded.
 * If anything here fails, the page stays a plain readable document.
 */
initMode();

const wide = window.matchMedia('(min-width: 900px)');
let destroy: (() => void) | undefined;
let request = 0;

async function apply(back?: () => void): Promise<void> {
  const mine = ++request;
  const layout = wide.matches ? await import('./layouts/day') : await import('./layouts/ticket');
  if (mine !== request) return;
  destroy?.();
  destroy = layout.mount();
  ScrollTrigger.refresh();
  back?.();
}

wide.addEventListener('change', () => void apply(holdPlace()));
// pinning also switches on and off with height (a phone on its side) and the motion setting
for (const query of ['(min-height: 520px)', '(prefers-reduced-motion: reduce)']) {
  window.matchMedia(query).addEventListener('change', () => {
    const back = holdPlace();
    window.setTimeout(() => {
      ScrollTrigger.refresh();
      back();
    }, 250);
  });
}
void apply();
