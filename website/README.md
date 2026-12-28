# Public website

One page. At 900px and wider it is "One Day" (a morning town, one job followed hour by hour, nightfall).
Below 900px it is "The Ticket" (the job post prints, flips, tears, gets stamped and is answered).
The app is not launched: no download buttons, no claims about users, ratings, earnings or safety, and all
jobs and people shown are examples.

## Pages

- `index.html`: the main page.
- `delete-account/index.html`: how to delete an account (Google Play needs this link). No script. The request address and the draft note come from `src/config.ts` (`DELETION_EMAIL`, `DELETION_TEXT_FINAL`); `scripts/ci/check_site_ready.js` fails a release until both are set.

## Run

```
cd website
npm ci
npm run dev        # open the address it prints
npm run build      # type check, then static files in dist/
npm run preview    # serve dist/ with the same security headers as the host
```

## Hosting

`vercel.json` holds the build settings and headers (a content security policy with no outside hosts,
nosniff, no-referrer, frame blocking, and `noindex`). The project root on the host must be `website/`.
It is set to `noindex` because it is a temporary preview under a working name: remove the header in
`vercel.json` and the robots tag in `index.html` when it should be found.

## How it is put together

- `index.html` is the whole page; every piece of text is written once. `partials/` is shared markup,
  inlined with `<!--@name-->`. `src/config.ts` holds `PRODUCT_NAME`, the only place the name is written.
- `src/styles/` has `base` and `ticket` (shared), `desk` (900px and up), `phone` (below).
- `src/main.ts` downloads only `layouts/day.ts` or `layouts/ticket.ts`, and swaps them if the window
  crosses 900px. Each builds its animated stage by copying the page's own cards, hidden from screen
  readers, and removes it again on the way out.
- Without JavaScript, or with reduced motion, or on screens under 520px tall, nothing is pinned: the story
  is a plain list of five steps with a picture of each.
- `partials/town.html` and `dayline.html` are original drawings generated once by a seeded script.
- Photographs: `public/photos/`, listed in `CREDITS.md`. Change the footer credit if a photo changes.

## Dependencies

`gsap` 3.15.1 (not an open-source licence, see `CREDITS.md`), `vite` 8.3.6, `typescript` 7.0.2,
exact pins, `ignore-scripts=true`. No three.js: the scene is flat layered shapes, which SVG layers and
GSAP draw well without a 3D engine's weight or graphics-card risk.

## Font

The site serves `src/fonts/anek-latin-subset.woff2`, a Latin subset of the app's
`AnekLatin-Variable.ttf` (copied alongside). If you add a character outside Basic Latin and Latin-1,
rebuild the subset.
