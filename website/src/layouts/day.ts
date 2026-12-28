/** "One Day" (900px and wider): a morning town, one job followed hour by hour, and nightfall. */
import { rollingClock } from '../shared/clock';
import { ending } from '../shared/ending';
import { LIVE, copy, el, fit, gsap, pin, press, q, qa, settlePhotos, stamper } from '../shared/motion';

/** Time of each step (minutes after midnight) and where the sun sits (fraction of the stage). */
const TIMES = [660, 680, 795, 840, 990];
const SUN = [[0.47, 0.05], [0.51, 0.03], [0.6, 0.015], [0.73, 0.04], [0.87, 0.5]] as const;
/** How far each depth layer pans over the day, in percent of its width. */
const DEPTH = { '.l-far': -2.5, '.l-mid': -7, '.l-lights': -7, '.l-near': -17 };

/** The morning scene drifts apart as the page leaves it, nearer layers fastest. */
function morning(): () => void {
  const hero = q('.hero');
  const out = { trigger: hero, start: 'top top', end: 'bottom top', scrub: 0.3 };
  // explicit start at 0: the CSS entrance may still be running when this is set up
  const move = (selector: string, y: number) => gsap.fromTo(q(selector, hero), { y: 0 }, { y, ease: 'none', scrollTrigger: out });
  move('.scene .sun', 190);
  move('.l-far', 70);
  move('.l-mid', 34);
  move('.l-near', -14);

  const clock = rollingClock(q('.clock', hero));
  const time = { minutes: 360 };
  clock.set(time.minutes);
  gsap.to(time, { minutes: 420, duration: 1.5, delay: 0.15, ease: 'power3.out', onUpdate: () => clock.set(time.minutes) });
  return () => clock.restore();
}

function build(root: HTMLElement) {
  const stage = q('.stage', root);
  const skies = el('div', 'skies', ...TIMES.map(() => el('i')));
  const sun = el('i', 'sun');
  const town = el('div', 'town', ...Object.keys(DEPTH).map((layer) => copy(`.scene ${layer}`)));
  const line = copy('.scene .line-day');
  const clockEl = el('p', 'clock', el('span', 'clock-face'), el('small'));
  const card = (name: string, ...nodes: Node[]) => el('div', `card-at ${name}`, ...nodes);
  const job = () => copy('.snap .jc', root);
  const cards = [
    card('card-post', copy('.snap .slip', root)),
    card('card-job', el('div', 'snap-box', job(), copy('.snap .stamp', root), stamper())),
    card('card-who', copy('.snap .ap', root)),
    card('card-yes', copy('.snap .yes', root), el('i', 'tap')),
  ];
  const slot = el('div', 'deck-slot', el('div', 'deck', ...cards));
  for (const node of [skies, sun, town, line, clockEl, slot]) node.setAttribute('aria-hidden', 'true');
  stage.prepend(skies, sun, town);
  q('.stage-grid', root).prepend(clockEl);
  q('.stage-grid', root).append(slot);
  stage.append(line);
  return { stage, skies, sun, town, line, clockEl, slot, cards, nodes: [skies, sun, town, line, clockEl, slot] };
}

export function mount(): () => void {
  const media = gsap.matchMedia();
  media.add(LIVE, () => {
    const root = q('#story');
    const stopMorning = morning();
    root.classList.add('is-live');
    const { stage, skies, sun, town, line, clockEl, slot, cards, nodes } = build(root);
    const [post, job, who, yes] = cards as [HTMLElement, HTMLElement, HTMLElement, HTMLElement];
    const stopFit = fit(slot, 356, 330, 1.4);
    const clock = rollingClock(clockEl);
    clock.set(TIMES[0]!);

    const reel = q('.reel', line);
    const tags = qa('.tag', reel);
    const storyTag = q('.story-tag', reel);
    const hourOf = (i: number) => TIMES[i]! / 60 - 7;
    const pph = () => parseFloat(getComputedStyle(root).getPropertyValue('--pph'));
    const reelX = (i: number) => () => -hourOf(i) * pph();
    const sunAt = (i: number) => ({ x: () => SUN[i]![0] * stage.clientWidth, y: () => SUN[i]![1] * stage.clientHeight });

    // from a ticket on the hour strip to the middle of the deck, in the deck's own units
    const toTag = (i: number) => {
      const deck = q('.deck', slot).getBoundingClientRect();
      const box = stage.getBoundingClientRect();
      const k = deck.width / 340 || 1;
      const x = box.width / 2 + (4 - hourOf(i)) * pph() + storyTag.offsetWidth / 2;
      const y = box.height - line.offsetHeight + 38 + storyTag.offsetHeight / 2;
      return { x: (x - (deck.left - box.left + deck.width / 2)) / k, y: (y - (deck.top - box.top + deck.height / 2)) / k };
    };

    pin(root, 'top top', 0.45, ({ tl }) => {
      gsap.set(sun, sunAt(0));
      gsap.set(reel, { x: reelX(0) });
      gsap.set(qa(':scope > i', skies).slice(1), { opacity: 0 });
      gsap.set([job, who, yes], { opacity: 0 });
      gsap.set(qa('.l-lights > *', town), { opacity: 0 });
      const shown = (i: number) => tags.filter((t) => Number(t.dataset.t) <= hourOf(i) + 0.7 && t !== storyTag);
      gsap.set(tags.filter((t) => t !== storyTag && !shown(0).includes(t)), { opacity: 0, y: 44 });
      gsap.set(storyTag, { opacity: 0 });

      // the camera pans the whole day: near things move more than far things
      for (const [layer, xPercent] of Object.entries(DEPTH)) {
        tl.fromTo(q(layer, town), { xPercent: 0 }, { xPercent, duration: 5, ease: 'none' }, 0);
      }
      for (let i = 1; i < TIMES.length; i++) {
        tl.to(sun, { ...sunAt(i), duration: 0.7, ease: 'sine.inOut' }, i);
        tl.to(reel, { x: reelX(i), duration: 0.65 }, i);
        tl.to(qa(':scope > i', skies)[i]!, { opacity: 1, duration: 0.65, ease: 'none' }, i);
        const arriving = shown(i).filter((t) => !shown(i - 1).includes(t));
        if (arriving.length) tl.to(arriving, { opacity: 1, y: 0, duration: 0.3, stagger: 0.13, ease: 'power3.out' }, i + 0.35);
      }

      // the clock is worked out from the timeline's position, so a re-measure can never leave it behind
      const turn = gsap.parseEase('power2.inOut');
      tl.eventCallback('onUpdate', () => {
        const t = tl.time();
        const i = Math.min(TIMES.length - 1, Math.floor(t));
        const from = TIMES[Math.max(0, i - 1)]!;
        clock.set(from + (TIMES[i]! - from) * turn(Math.min(1, (t - i) / 0.55)));
      });

      // 11:00 the post is written
      tl.fromTo(post, { y: -70, opacity: 0, rotation: -3 }, { y: 0, opacity: 1, rotation: 0, duration: 0.45, ease: 'power3.out' }, 0.04);

      // 11:20 it drops into the day as a ticket, and comes back up as the job card people see
      tl.to(post, { x: () => toTag(1).x, y: () => toTag(1).y, scale: 0.26, duration: 0.34, ease: 'power2.in' }, 1);
      tl.to(post, { opacity: 0, duration: 0.06 }, 1.28);
      tl.fromTo(storyTag, { opacity: 0, scale: 1.5 }, { opacity: 1, scale: 1, duration: 0.2, ease: 'power3.out', immediateRender: false }, 1.26);
      tl.fromTo(
        job,
        { x: () => toTag(1).x, y: () => toTag(1).y, scale: 0.26, opacity: 0 },
        { x: 0, y: 0, scale: 1, opacity: 1, duration: 0.46, ease: 'power3.out', immediateRender: false },
        1.34,
      );

      // 1:15 the applicant slides in; the job steps back behind
      tl.to(job, { x: -96, y: -76, scale: 0.8, duration: 0.4 }, 2);
      tl.fromTo(who, { x: 320, y: 30, rotation: 5, opacity: 0 }, { x: 24, y: 40, rotation: 0, opacity: 1, duration: 0.45, ease: 'power3.out' }, 2.1);

      // 2:00 accepted: the job comes forward and is stamped
      tl.to(who, { x: 220, opacity: 0, duration: 0.28, ease: 'power2.in' }, 3);
      tl.to(job, { x: 0, y: 0, scale: 1, duration: 0.35, ease: 'power3.out' }, 3.05);
      press(tl, q('.stamper', job), q('.stamp', job), q('.snap-box', job), 3.28);

      // 4:30 "Yes, I'm coming", and the town switches its lights on
      tl.to(job, { x: 0, y: -62, scale: 0.84, duration: 0.35 }, 4);
      tl.fromTo(yes, { x: 0, y: 250, opacity: 0 }, { y: 142, opacity: 1, duration: 0.35, ease: 'power3.out' }, 4.08);
      const reply = yes.querySelectorAll('.fake-btn, .msg-in');
      tl.fromTo(q('.tap', yes), { scale: 0.3, opacity: 0.9 }, { scale: 2.2, opacity: 0, duration: 0.25, ease: 'power2.out', immediateRender: false }, 4.46);
      tl.to(reply, { scale: 0.95, duration: 0.06 }, 4.46).to(reply, { scale: 1, duration: 0.14, ease: 'power3.out' }, 4.52);
      tl.fromTo(q('.yes-after', yes), { opacity: 0, y: 12 }, { opacity: 1, y: 0, duration: 0.2, ease: 'power3.out' }, 4.6);
      tl.to(qa('.l-lights > *', town), { opacity: 1, duration: 0.04, stagger: 0.012, ease: 'none' }, 4.15);
    });

    settlePhotos();
    const stopEnding = ending();
    return () => {
      root.classList.remove('is-live');
      stopMorning();
      stopFit();
      nodes.forEach((node) => node.remove());
      stopEnding();
    };
  });
  return () => media.revert();
}
