import { ScrollTrigger } from 'gsap/ScrollTrigger';

/** "I want work" / "I need help": sets html[data-mode]; CSS swaps copy and accent. */
export function initMode(): void {
  const radios = [...document.querySelectorAll<HTMLInputElement>('input[name="mode"]')];
  const apply = () => {
    document.documentElement.dataset.mode = radios.find((r) => r.checked)?.value ?? 'seek';
  };
  radios.forEach((r) =>
    r.addEventListener('change', () => {
      apply();
      // copy lengths differ, so page offsets can move
      requestAnimationFrame(() => ScrollTrigger.refresh());
    }),
  );
  apply(); // a reload can restore the checked radio
}
