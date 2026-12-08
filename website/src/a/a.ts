import { initMode } from '../shared/mode';
import { fit, gsap, q, qa, story } from '../shared/story';

initMode();

const root = q('#story');
story({
  root,
  panels: qa('.step', root),
  start: 'top 45%',
  build: (tl) => {
    const stopFit = fit(q('.deck-slot'), 372, 540);
    const ticket = q('.ticket');
    const [post, job] = qa('.face');
    const words = qa('.words p');
    const stamp = q('.ticket > .stamp');
    const stub = q('.stub');

    words.forEach((word, i) => {
      if (i === 0) return;
      gsap.set(word, { yPercent: 100, y: 0, opacity: 0 });
      // on phones the last word would sit under the reply button, so it stays out
      const opacity = i === words.length - 1 && window.innerWidth < 900 ? 0 : 1;
      tl.to(words[i - 1]!, { yPercent: -100, opacity: 0 }, i).to(word, { yPercent: 0, opacity }, i);
    });

    // 1. the post prints out of the slot
    tl.fromTo(ticket, { yPercent: -58 }, { yPercent: 0, duration: 0.65, ease: 'power2.out' }, 0);

    // 2. it flips into the job card that people nearby see
    tl.fromTo(post!, { rotationY: 0 }, { rotationY: -180, duration: 0.55 }, 1);
    tl.fromTo(job!, { rotationY: 180 }, { rotationY: 0, duration: 0.55 }, 1);
    qa('.ring').forEach((ring, i) => {
      tl.fromTo(ring, { scale: 0.5, opacity: 0.7 }, { scale: 2, opacity: 0, duration: 0.5, ease: 'power1.out', immediateRender: false }, 1.35 + i * 0.18);
    });

    tl.to(q('.stub-code'), { opacity: 0, duration: 0.2 }, 1.2);
    tl.fromTo(q('.stub-apply'), { opacity: 0 }, { opacity: 1, duration: 0.2 }, 1.4);

    // 3. the stub tears off with the applicant on it
    tl.to(stub, { y: 34, rotation: 4, duration: 0.4, ease: 'power3.out' }, 2.05);
    tl.to(q('.stub-apply'), { opacity: 0, duration: 0.15, immediateRender: false }, 2.15);
    tl.to(q('.stub-who'), { opacity: 1, duration: 0.2 }, 2.3);

    // 4. stamped
    tl.fromTo(stamp, { opacity: 0, scale: 2.6, rotation: 8 }, { opacity: 1, scale: 1, rotation: -9, duration: 0.28, ease: 'power3.in' }, 3.1);
    tl.to(ticket, { y: 10, duration: 0.07, ease: 'none' }, 3.38).to(ticket, { y: 0, duration: 0.18, ease: 'power2.out' }, 3.45);
    tl.to(stub, { y: 0, rotation: 0, duration: 0.3 }, 3.45);

    // 5. "Yes, I'm coming"
    const yes = q('.deck-yes');
    const reply = yes.querySelectorAll('.fake-btn, .msg-in');
    tl.fromTo(yes, { opacity: 0, y: 60 }, { opacity: 1, y: 0, duration: 0.3, ease: 'power2.out' }, 4.05);
    tl.to(reply, { scale: 0.94, duration: 0.08 }, 4.42).to(reply, { scale: 1, duration: 0.12 }, 4.5);
    tl.fromTo(q('.yes-after', yes), { opacity: 0, y: 8 }, { opacity: 1, y: 0, duration: 0.2 }, 4.55);

    return stopFit;
  },
});
