/** "The Ticket" (below 900px): the post prints, flips, tears, gets stamped, and is answered. */
import { ending } from '../shared/ending';
import { LIVE, copy, el, fit, gsap, pin, press, q, qa, settlePhotos, stamper } from '../shared/motion';

function build(root: HTMLElement) {
  const words = el('div', 'words', ...['Posted', 'Nearby', 'Applied', 'Confirmed', 'Coming'].map((w) => el('p', '', w)));
  const face = (name: string, source: string) => el('div', `face ${name}`, copy(source, root));
  const stub = el('div', 'stub notch', el('i', 'teeth'), el('span', 'stub-code'));
  const apply = el('span', 'fake-btn', el('span', 's', 'Apply'), el('span', 'h', 'Waiting for applicants'));
  stub.append(apply, copy('.ap', root));
  const ticket = el(
    'div', 'ticket',
    el('div', 'flip', face('face-post', '.snap .slip'), face('face-job', '.snap .jc'), el('i', 'teeth')),
    stub, copy('.snap .stamp', root), stamper(),
  );
  const yes = el('div', 'deck-yes', copy('.snap .yes', root));
  const tap = el('i', 'tap');
  const deck = el('div', 'deck', el('i', 'ring'), el('i', 'ring'), el('i', 'slot'), el('div', 'print', ticket), yes, tap);
  const slot = el('div', 'deck-slot', deck);
  words.setAttribute('aria-hidden', 'true');
  slot.setAttribute('aria-hidden', 'true');
  q('.stage', root).prepend(words);
  q('.stage-grid', root).append(slot);
  return { words, slot, deck, ticket, stub, apply, yes, tap };
}

export function mount(): () => void {
  const media = gsap.matchMedia();
  media.add(LIVE, () => {
    const root = q('#story');
    root.classList.add('is-live');
    const { words, slot, deck, ticket, stub, apply, yes, tap } = build(root);
    const stopFit = fit(slot, 372, 540, 1.35);
    const [post, job] = qa('.face', deck);
    const teeth = qa('.teeth', deck);
    const who = q('.ap', stub);

    pin(root, 'top 45%', 0.35, ({ tl }) => {
      qa('p', words).forEach((word, i, all) => {
        if (i === 0) return;
        gsap.set(word, { yPercent: 100, y: 0, opacity: 0 });
        // the last word would sit under the reply button, so it stays out
        tl.to(all[i - 1]!, { yPercent: -100, opacity: 0 }, i).to(word, { yPercent: 0, opacity: i === all.length - 1 ? 0 : 1 }, i);
      });

      // 1. printed out of the slot in three pushes, like a ticket machine
      gsap.set(ticket, { yPercent: -66 });
      [-44, -22, 0].forEach((yPercent, i) => tl.to(ticket, { yPercent, duration: 0.16, ease: 'power3.out' }, 0.04 + i * 0.22));

      // 2. it lifts, flips into the job card and sends rings out to people nearby
      tl.to(ticket, { scale: 1.07, duration: 0.28, ease: 'power2.out' }, 1).to(ticket, { scale: 1, duration: 0.28, ease: 'power2.in' }, 1.3);
      tl.fromTo(post!, { rotationY: 0 }, { rotationY: -180, duration: 0.58 }, 1);
      tl.fromTo(job!, { rotationY: 180 }, { rotationY: 0, duration: 0.58 }, 1);
      qa('.ring', deck).forEach((ring, i) => {
        tl.fromTo(ring, { scale: 0.5, opacity: 0.7 }, { scale: 2, opacity: 0, duration: 0.45, ease: 'power1.out', immediateRender: false }, 1.4 + i * 0.16);
      });
      tl.to(q('.stub-code', stub), { opacity: 0, duration: 0.2 }, 1.2);
      tl.fromTo(apply, { opacity: 0, y: 10 }, { opacity: 1, y: 0, duration: 0.2, ease: 'power3.out' }, 1.4);

      // 3. Apply is pressed; the stub rips from one corner, then comes away
      gsap.set(tap, { x: 142, y: 322 });
      tl.fromTo(tap, { scale: 0.3, opacity: 0.9 }, { scale: 1.8, opacity: 0, duration: 0.22, ease: 'power2.out', immediateRender: false }, 2);
      tl.to(apply, { scale: 0.95, duration: 0.06 }, 2).to(apply, { scale: 1, duration: 0.08 }, 2.06);
      tl.to(teeth, { opacity: 1, duration: 0.02 }, 2.14);
      tl.to(stub, { rotation: 3.5, transformOrigin: '0% 0%', duration: 0.14, ease: 'power2.in' }, 2.14);
      tl.to(stub, { y: 36, rotation: 5, duration: 0.3, ease: 'power3.out' }, 2.3);
      tl.to(apply, { opacity: 0, duration: 0.1, immediateRender: false }, 2.22);
      tl.fromTo(who, { opacity: 0, y: 10 }, { opacity: 1, y: 0, duration: 0.22, ease: 'power3.out' }, 2.32);

      // 4. the stub comes back and the stamp comes down
      tl.to(stub, { y: 0, rotation: 0, duration: 0.2 }, 3).to(teeth, { opacity: 0, duration: 0.05 }, 3.18);
      press(tl, q('.stamper', ticket), q('.ticket > .stamp', deck), ticket, 3.12);

      // 5. "Yes, I'm coming"
      const reply = yes.querySelectorAll('.fake-btn, .msg-in');
      tl.fromTo(yes, { opacity: 0, y: 70 }, { opacity: 1, y: 0, duration: 0.3, ease: 'power3.out' }, 4.05);
      tl.fromTo(tap, { x: 142, y: 430, scale: 0.3, opacity: 0.9 }, { scale: 2, opacity: 0, duration: 0.24, ease: 'power2.out', immediateRender: false }, 4.42);
      tl.to(reply, { scale: 0.94, duration: 0.07 }, 4.42).to(reply, { scale: 1, duration: 0.12, ease: 'power3.out' }, 4.49);
      tl.fromTo(q('.yes-after', yes), { opacity: 0, y: 10 }, { opacity: 1, y: 0, duration: 0.2, ease: 'power3.out' }, 4.55);
    });

    settlePhotos();
    const stopEnding = ending();
    return () => {
      root.classList.remove('is-live');
      stopFit();
      words.remove();
      slot.remove();
      stopEnding();
    };
  });
  return () => media.revert();
}
