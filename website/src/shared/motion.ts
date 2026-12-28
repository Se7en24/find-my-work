import { gsap } from 'gsap';
import { ScrollTrigger } from 'gsap/ScrollTrigger';

gsap.registerPlugin(ScrollTrigger);
// phone browser toolbars resize the viewport while scrolling; do not re-measure for that
ScrollTrigger.config({ ignoreMobileResize: true });
export { gsap, ScrollTrigger };

/** Motion is an upgrade: only when it is welcome and the screen is tall enough to pin. */
export const LIVE = '(prefers-reduced-motion: no-preference) and (min-height: 520px)';

export function q<T extends Element = HTMLElement>(selector: string, parent: ParentNode = document): T {
  const found = parent.querySelector<T>(selector);
  if (!found) throw new Error(`missing ${selector}`);
  return found;
}
export function qa<T extends Element = HTMLElement>(selector: string, parent: ParentNode = document): T[] {
  return [...parent.querySelectorAll<T>(selector)];
}

/** A decorative element. Anything built here is hidden from screen readers by its stage. */
export function el(tag: string, className = '', ...children: (Node | string)[]): HTMLElement {
  const node = document.createElement(tag);
  node.className = className;
  node.append(...children);
  return node;
}
/** Copy a piece of the page's own markup into the stage, so no text is written twice. */
export function copy(selector: string, parent: ParentNode = document): HTMLElement {
  const clone = q(selector, parent).cloneNode(true) as HTMLElement;
  // never inherit a position an animation has given the original
  clone.removeAttribute('style');
  return clone;
}

export interface Story {
  root: HTMLElement;
  /** Step panels: panel i is on screen during timeline time [i, i+1]. */
  panels: HTMLElement[];
  start?: string;
  tl: gsap.core.Timeline;
}

/** Pin the five steps and give the caller a scroll-scrubbed timeline of length five. */
export function pin(root: HTMLElement, start: string, scrub: number, build: (s: Story) => void): void {
  const panels = qa('.step', root);
  const tl = gsap.timeline({
    defaults: { ease: 'power2.inOut', duration: 0.45 },
    scrollTrigger: { trigger: root, start, end: 'bottom bottom', scrub, invalidateOnRefresh: true },
  });
  panels.forEach((panel, i) => {
    if (i === 0) return;
    gsap.set(panel, { opacity: 0, y: 32 });
    tl.to(panels[i - 1]!, { opacity: 0, y: -32, duration: 0.18, ease: 'power1.in' }, i);
    tl.to(panel, { opacity: 1, y: 0, duration: 0.3, ease: 'power3.out' }, i + 0.18);
  });
  build({ root, panels, tl });
  tl.set({}, {}, panels.length);
}

/** Scale a fixed-size design box to fit its slot (sets --fit on the slot). */
export function fit(slot: HTMLElement, width: number, height: number, max: number): () => void {
  const observer = new ResizeObserver(() => {
    const k = Math.min(max, slot.clientWidth / width, slot.clientHeight / height);
    if (k > 0) slot.style.setProperty('--fit', k.toFixed(3));
  });
  observer.observe(slot);
  return () => observer.disconnect();
}

/** A rubber stamp comes down, presses, lifts away and leaves the "Confirmed" mark behind. */
export function stamper(): HTMLElement {
  return el('i', 'stamper', el('i', 'stamper-knob'), el('i', 'stamper-neck'), el('i', 'stamper-base'));
}
export function press(tl: gsap.core.Timeline, tool: Element, mark: Element, jolt: Element, at: number): void {
  tl.fromTo(tool, { opacity: 0 }, { opacity: 1, duration: 0.04, ease: 'none', immediateRender: false }, at);
  tl.fromTo(tool, { y: -190, rotation: -22 }, { y: 0, rotation: -9, duration: 0.26, ease: 'power3.in', immediateRender: false }, at);
  tl.fromTo(mark, { opacity: 0, scale: 1.12, rotation: -9 }, { opacity: 1, scale: 1, rotation: -9, duration: 0.04, ease: 'none' }, at + 0.26);
  tl.to(jolt, { y: 9, duration: 0.05, ease: 'none' }, at + 0.26);
  tl.to(jolt, { y: 0, duration: 0.16, ease: 'power3.out' }, at + 0.31);
  tl.to(tool, { y: -150, rotation: 6, duration: 0.24, ease: 'power2.out' }, at + 0.36);
  tl.to(tool, { opacity: 0, duration: 0.1, ease: 'none' }, at + 0.5);
}

/** Photographs settle from slightly enlarged to true size as they come up the screen. */
export function settlePhotos(): void {
  qa('.frame img').forEach((img) => {
    gsap.fromTo(img, { scale: 1.16 }, { scale: 1, ease: 'none', scrollTrigger: { trigger: img.closest('.frame'), start: 'top bottom', end: 'center 45%', scrub: 0.3 } });
  });
}
