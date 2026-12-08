import { initMode } from '../shared/mode';
import { fit, gsap, q, qa, story } from '../shared/story';

initMode();

const root = q('#story');

/** Hour of each step, counted from 7 AM, and where the sun sits (fraction of the stage). */
const HOURS = [4, 4.33, 6.25, 7, 9.5];
const SUN_WIDE = [[0.47, 0.03], [0.51, 0.02], [0.59, 0.01], [0.73, 0.03], [0.87, 0.5]] as const;
const SUN_NARROW = [[0.56, 0.03], [0.6, 0.015], [0.68, 0.005], [0.74, 0.02], [0.78, 0.09]] as const;

story({
  root,
  panels: qa('.step', root),
  build: (tl) => {
    const stage = q('.stage', root);
    const stopFit = fit(q('.deck-slot', root), 356, 330, 1.45);
    const sun = q('.sun', stage);
    const reel = q('.reel', stage);
    const clock = q('.clock-reel', stage);
    const skies = qa('.skies i', stage);
    const cards = qa('.card-at', stage);
    const tags = qa('.tag', reel);

    const sunAt = (i: number) => {
      const spot = () => (stage.clientWidth < 900 ? SUN_NARROW : SUN_WIDE)[i]!;
      return { x: () => spot()[0] * stage.clientWidth, y: () => spot()[1] * stage.clientHeight };
    };
    const hourAt = (i: number) => () => -HOURS[i]! * parseFloat(getComputedStyle(root).getPropertyValue('--pph'));

    gsap.set(sun, sunAt(0));
    gsap.set(reel, { x: hourAt(0) });
    gsap.set(skies.slice(1), { opacity: 0 });
    gsap.set(cards.slice(1), { opacity: 0, xPercent: 60 });
    // tickets appear when the day reaches them
    const shown = (hour: number) => tags.filter((t) => Number(t.style.getPropertyValue('--t')) <= hour + 0.7);
    gsap.set(tags.filter((t) => !shown(HOURS[0]!).includes(t)), { opacity: 0, y: 40 });

    for (let i = 1; i < HOURS.length; i++) {
      tl.to(sun, { ...sunAt(i), duration: 0.6 }, i);
      tl.to(reel, { x: hourAt(i), duration: 0.6 }, i);
      tl.to(skies[i]!, { opacity: 1, duration: 0.6, ease: 'none' }, i);
      tl.to(clock, { yPercent: (-100 / HOURS.length) * i, duration: 0.4 }, i);
      tl.to(cards[i - 1]!, { opacity: 0, xPercent: -50, duration: 0.25, ease: 'power1.in' }, i);
      tl.to(cards[i]!, { opacity: 1, xPercent: 0, duration: 0.35, ease: 'power2.out' }, i + 0.2);
      const arriving = shown(HOURS[i]!).filter((t) => !shown(HOURS[i - 1]!).includes(t));
      if (arriving.length) tl.to(arriving, { opacity: 1, y: 0, duration: 0.3, stagger: 0.1, ease: 'power2.out' }, i + 0.3);
    }

    // the story's own ticket drops onto 11 AM, and the stamp lands at 2 PM
    tl.fromTo(q('.story-tag', reel), { y: -60, opacity: 0 }, { y: 0, opacity: 1, duration: 0.3, ease: 'power2.out' }, 0.5);
    tl.fromTo(q('.card-at .stamp', stage), { opacity: 0, scale: 2.4, rotation: 8 }, { opacity: 1, scale: 1, rotation: -9, duration: 0.25, ease: 'power3.in' }, 3.55);
    const after = q('.card-at .yes-after', stage);
    tl.fromTo(after, { opacity: 0, y: 12 }, { opacity: 1, y: 0, duration: 0.2 }, 4.6);
    tl.to(q('.sk-lights', stage), { opacity: 1, duration: 0.5, ease: 'none' }, 4.4);

    return stopFit;
  },
});
