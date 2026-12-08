# Public website (design round 1)

Three hero and scroll-story directions to compare. The app is not launched: no download
buttons, no claims about users, ratings, earnings or safety, and all jobs and people shown are examples.

| Page | Direction |
|---|---|
| `/` | Chooser |
| `/a/` | The Ticket: huge type, one job ticket that prints, flips, tears and gets stamped |
| `/b/` | The Town: a drawn, imaginary river town that the camera moves through |
| `/c/` | One Day: morning to night, with a rolling clock and jobs along an hour strip |

## Run

```
cd website
npm ci
npm run dev        # open the address it prints
npm run build      # type check, then static files in dist/
npm run preview    # serve dist/
```

`dist/` is plain static files with relative links. Opening them straight from disk does not work
(module scripts need a web server).

## How it is put together

- `src/config.ts` holds `PRODUCT_NAME`, the only place the name is written. `vite.config.ts` puts it
  into the HTML at build time, so it shows with JavaScript off. `public/mark.svg` is the mark.
- `partials/` is shared markup (job card, story steps, header, closing screen), inlined with
  `<!--@name-->`.
- `src/shared/` is tokens, the job card (copied from the app's `job_card.dart`), the mode switch and
  the scroll-story helper.
- Each story is an ordinary list of five steps. Script turns it into a pinned stage only when motion is
  allowed (`prefers-reduced-motion`) and the screen is at least 520px tall.
- `partials/town.html`, `skyline.html` and `route.html` are original drawings generated once by a
  seeded script; edit them as SVG. There are no photographs.

## Dependencies

`gsap` 3.15.1 (ScrollTrigger; GreenSock's own "no charge" licence, not open source), `vite` 8.3.6 and
`typescript` 7.0.2, exact pins, `ignore-scripts=true`.

## Font

Anek Latin, SIL OFL 1.1 (`public/fonts/OFL.txt`). `src/fonts/AnekLatin-Variable.ttf` is a copy of the
app's file. The site serves `anek-latin-subset.woff2`, a Latin subset of it with both the weight and
width axes. If you add a character outside Basic Latin and Latin-1, rebuild the subset.

## Before going public

- Pick one direction and remove the other two and the chooser.
- Add a privacy notice and a contact address if the site collects anything (today it collects nothing:
  no forms, cookies, analytics or outside requests).
- Add share-preview tags, a canonical address and a social image once there is a domain.
