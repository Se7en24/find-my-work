import { initMode } from '../shared/mode';
import { gsap, q, qa, story } from '../shared/story';

initMode();

const root = q('#story');
const hero = q('.hero', root);
const panels = [hero, ...qa('.step', root)];

/** Camera key frames, in map units: where to look and how close (narrow = phones). Index = panel. */
const SHOTS: { x: number; y: number; z: number; narrow?: number }[] = [
  { x: 800, y: 540, z: 0.85 }, // the whole town
  { x: 896, y: 540, z: 1.4 }, // the hotel
  { x: 790, y: 540, z: 0.85 }, // everything nearby
  { x: 650, y: 475, z: 1.1, narrow: 0.85 }, // college to hotel
  { x: 940, y: 520, z: 1.4, narrow: 1.1 }, // the stamp
  { x: 800, y: 540, z: 1.05, narrow: 0.94 }, // on the way
];

story({
  root,
  panels,
  build: (tl) => {
    const viewport = q('.viewport');
    const world = q('.world');
    const main = q('.pin.main');
    const you = q('.you');

    const camera = (i: number) => {
      const { x, y, z, narrow } = SHOTS[i]!;
      const w = viewport.clientWidth;
      const h = viewport.clientHeight;
      const phone = w < 600;
      const scale = Math.max(w / 1600, h / 1200, phone ? 0.62 * (narrow ?? z) : z);
      const clamp = gsap.utils.clamp;
      return { x: clamp(w - 1600 * scale, 0, w / 2 - x * scale), y: clamp(h - 1200 * scale, 0, h / 2 - y * scale), scale };
    };
    const view = (i: number) => ({
      x: () => camera(i).x,
      y: () => camera(i).y,
      scale: () => camera(i).scale,
    });

    gsap.set(world, view(0));
    SHOTS.forEach((_, i) => {
      if (i > 0) tl.to(world, { ...view(i), duration: 0.7 }, i);
    });
    tl.set(hero, { pointerEvents: 'none' }, 1.2);

    // hero: only the hotel is not yet posted
    gsap.set(main, { opacity: 0, y: -50 });
    tl.to(main, { opacity: 1, y: 0, duration: 0.35, ease: 'power2.out' }, 1.35);

    // the example tickets of the hero clear out for the story, then fill the town again
    const extras = qa('.pin.extra');
    tl.to(extras, { opacity: 0, y: -24, duration: 0.3, stagger: 0.02 }, 1);
    tl.fromTo(q('.radius'), { scale: 0.1, opacity: 0 }, { scale: 1, opacity: 1, duration: 0.5, ease: 'power2.out' }, 2.15);
    tl.fromTo(extras, { opacity: 0, y: -60 }, { opacity: 1, y: 0, duration: 0.22, stagger: 0.045, ease: 'power2.out', immediateRender: false }, 2.3);

    // 3. someone at the college applies
    tl.to(extras, { opacity: 0, duration: 0.25 }, 3).to(q('.radius'), { opacity: 0, duration: 0.3 }, 3);
    tl.fromTo(you, { scale: 0 }, { scale: 1, duration: 0.2, ease: 'power2.out' }, 3.1);
    tl.fromTo(qa('.dot'), { opacity: 0 }, { opacity: 1, duration: 0.05, stagger: 0.02 }, 3.3);

    // 4. confirmed
    tl.fromTo(q('.map-stamp'), { opacity: 0, scale: 2.4 }, { opacity: 1, scale: 1, duration: 0.28, ease: 'power3.in' }, 4.25);

    // 5. on the way
    const dots = qa('.dot').map((d) => ({ x: Number(d.style.getPropertyValue('--x')), y: Number(d.style.getPropertyValue('--y')) }));
    const from = dots[0]!;
    tl.to(you, { keyframes: { x: dots.map((d) => d.x - from.x), y: dots.map((d) => d.y - from.y), easeEach: 'none' }, duration: 0.6, ease: 'none' }, 5.05);
    tl.fromTo(q('.bubble'), { opacity: 0, y: 24 }, { opacity: 1, y: 0, duration: 0.2, ease: 'power2.out' }, 5.55);
    tl.to(extras.filter((pin) => !pin.classList.contains('under-reply')), { opacity: 1, duration: 0.2 }, 5.6);

    // the hero button and keyboard focus move through the pinned story
    const button = q<HTMLAnchorElement>('.btn', hero);
    const jump = (panel: number, behavior: ScrollBehavior) => {
      const top = root.getBoundingClientRect().top + window.scrollY;
      const range = root.offsetHeight - window.innerHeight;
      window.scrollTo({ top: top + (range * panel) / panels.length, behavior });
    };
    const onClick = (event: Event) => {
      event.preventDefault();
      jump(1.75, 'smooth');
    };
    const onFocus = () => {
      if (window.scrollY > window.innerHeight / 2) jump(0, 'auto');
    };
    button.addEventListener('click', onClick);
    button.addEventListener('focus', onFocus);
    return () => {
      button.removeEventListener('click', onClick);
      button.removeEventListener('focus', onFocus);
    };
  },
});
