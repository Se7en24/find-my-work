import { el } from './motion';

/**
 * Turns a "7:00 AM" clock into rolling digit columns. set() takes minutes since
 * midnight. restore() puts the text back.
 */
export function rollingClock(clock: HTMLElement): { set: (minutes: number) => void; restore: () => void } {
  const face = clock.querySelector<HTMLElement>('.clock-face')!;
  const suffix = clock.querySelector<HTMLElement>('small')!;
  const before = [face.textContent ?? '', suffix.textContent ?? ''] as const;
  // each column is a strip of digits; CSS rolls it to the new value, so it always rests on a whole digit
  const column = (digits: number) => el('span', 'digit', ...Array.from({ length: digits }, (_, i) => el('i', '', String(i))));
  const [h1, h2, m1, m2] = [column(2), column(10), column(6), column(10)];
  face.replaceChildren(h1, h2, el('span', '', ':'), m1, m2);
  const show = (digit: HTMLElement, value: number) => {
    digit.style.transform = `translateY(${-value * 0.86}em)`;
  };
  return {
    set(minutes) {
      const total = Math.round(minutes);
      const hour = Math.floor(total / 60) % 24;
      const twelve = ((hour + 11) % 12) + 1;
      show(h1, 1);
      show(h2, twelve % 10);
      show(m1, Math.floor((total % 60) / 10));
      show(m2, total % 10);
      h1.style.display = twelve >= 10 ? '' : 'none';
      const half = hour >= 12 ? 'PM' : 'AM';
      if (suffix.textContent !== half) suffix.textContent = half;
    },
    restore() {
      face.textContent = before[0];
      suffix.textContent = before[1];
    },
  };
}
