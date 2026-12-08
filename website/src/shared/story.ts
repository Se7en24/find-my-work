import { gsap } from 'gsap';
import { ScrollTrigger } from 'gsap/ScrollTrigger';

gsap.registerPlugin(ScrollTrigger);
export { gsap };

/** Motion is an upgrade: only when it is welcome and the screen is tall enough to pin. */
export const LIVE = '(prefers-reduced-motion: no-preference) and (min-height: 520px)';

export interface StoryOptions {
  /** Element that gets .is-live and drives the scroll. */
  root: HTMLElement;
  /** Panels shown one at a time; panel i is on screen during timeline time [i, i+1]. */
  panels: HTMLElement[];
  /** ScrollTrigger start. */
  start?: string;
  /** Adds the stage animation; returns an optional cleanup. */
  build: (tl: gsap.core.Timeline) => void | (() => void);
}

export function story({ root, panels, start = 'top top', build }: StoryOptions): void {
  gsap.matchMedia().add(LIVE, () => {
    root.classList.add('is-live');
    const tl = gsap.timeline({
      defaults: { ease: 'power2.inOut', duration: 0.45 },
      scrollTrigger: { trigger: root, start, end: 'bottom bottom', scrub: 0.4, invalidateOnRefresh: true },
    });
    panels.forEach((panel, i) => {
      if (i === 0) return;
      gsap.set(panel, { opacity: 0, y: 28 });
      tl.to(panels[i - 1]!, { opacity: 0, y: -28, duration: 0.18, ease: 'power1.in' }, i);
      tl.to(panel, { opacity: 1, y: 0, duration: 0.25, ease: 'power2.out' }, i + 0.18);
    });
    const cleanup = build(tl);
    tl.set({}, {}, panels.length); // total length = number of panels
    return () => {
      root.classList.remove('is-live');
      cleanup?.();
    };
  });
}

/** Scale a fixed-size design box to fit its slot (sets --fit on the slot). */
export function fit(slot: HTMLElement, width: number, height: number, max = 1.35): () => void {
  const observer = new ResizeObserver(() => {
    const k = Math.min(max, slot.clientWidth / width, slot.clientHeight / height);
    if (k > 0) slot.style.setProperty('--fit', k.toFixed(3));
  });
  observer.observe(slot);
  return () => observer.disconnect();
}

export function q<T extends Element = HTMLElement>(selector: string, parent: ParentNode = document): T {
  const el = parent.querySelector<T>(selector);
  if (!el) throw new Error(`missing ${selector}`);
  return el;
}
export function qa<T extends Element = HTMLElement>(selector: string, parent: ParentNode = document): T[] {
  return [...parent.querySelectorAll<T>(selector)];
}
