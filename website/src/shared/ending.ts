import { rollingClock } from './clock';
import { copy, el, gsap, q, qa } from './motion';

/** The ending, both layouts: evening photograph darkens, the town rises, windows come on one by one. */
export function ending(): () => void {
  const night = q('.night');
  const stage = q('.night-stage', night);
  night.classList.add('is-live');
  const town = el('div', 'town', copy('.scene .l-mid'), copy('.scene .l-lights'));
  town.setAttribute('aria-hidden', 'true');
  stage.append(town);
  const clock = rollingClock(q('.clock', night));
  const time = { minutes: 18 * 60 };
  clock.set(time.minutes);

  const tl = gsap.timeline({
    defaults: { ease: 'none' },
    scrollTrigger: { trigger: night, start: 'top 70%', end: 'bottom bottom', scrub: 0.5 },
  });
  tl.fromTo(q('.night-photo img', night), { scale: 1.2 }, { scale: 1, duration: 1 }, 0);
  tl.fromTo(q('.shade', night), { opacity: 0.62 }, { opacity: 0.82, duration: 0.8 }, 0.1);
  tl.fromTo(town, { yPercent: 70 }, { yPercent: 0, duration: 0.55, ease: 'power2.out' }, 0.1);
  tl.fromTo(q('.moon', night), { y: 180, opacity: 0 }, { y: 0, opacity: 1, duration: 0.5, ease: 'power2.out' }, 0.35);
  tl.to(time, { minutes: 23 * 60, duration: 0.75, onUpdate: () => clock.set(time.minutes) }, 0.15);
  tl.fromTo(qa('.l-lights > *', town), { opacity: 0 }, { opacity: 1, duration: 0.03, stagger: 0.008 }, 0.45);
  tl.set({}, {}, 1);

  return () => {
    night.classList.remove('is-live');
    town.remove();
    clock.restore();
  };
}
