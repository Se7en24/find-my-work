# Find My Work launch videos: script and plan

There are four videos from the same scenes, all in English, using on-screen words and music with no voice.

| Video | Size | Length | For |
|---|---|---|---|
| Short, wide | 1920 x 1080 | 60 s | YouTube, LinkedIn, website |
| Short, tall | 1080 x 1920 | 30 s | Instagram Reels, WhatsApp status, Shorts |
| Detailed, wide | 1920 x 1080 | 93 s | YouTube, website, investor or partner demos |
| Detailed, tall | 1080 x 1920 | 50 s | Instagram, WhatsApp |

**The idea:** each video follows one job through one day, from "one helper short" at 4 PM to rated and paid at 11 PM. A clock in the corner keeps the time. The job card is shaped like the ticket in the app's logo, and the video ends on the logo.

**Honesty rules:** the app has not launched. Every job, place and person shown is an example, and the last frame says so. The videos make no claims about users, ratings or earnings, and show no help-line numbers until you have checked them. The screens are clean redraws in the app's colours and font, because the real screenshots carry "DEMO" names and test-build notices. Every rule shown matches the app as built; the cancel rules come from its settings.

## Short version (9 scenes)

| # | Time (wide) | On screen | Words |
|---|---|---|---|
| 1 | 0.0 to 4.5 s | 4:00 PM. A line opens and leaves an empty dashed place where a person should be. | One helper ... short tonight. |
| 2 | 4.5 to 10.5 s | The job card fills in line by line, then "Post job" turns into "Posted". | Post a short job in a minute. |
| 3 | 10.5 to 17.0 s | The card drops into a worker's phone at the top, because it's the nearest job. The pay is marked in lime. | Workers nearby see it. Pay shown first. |
| 4 | 17.0 to 23.5 s | A map circle ("about 2 to 4 km away") closes onto the pin after "Accepted". | Home address stays private until you accept. |
| 5 | 23.5 to 30.5 s | Two applications arrive. One is accepted and the next becomes the backup. | Apply in one tap. Keep a backup. |
| 6 | 30.5 to 37.0 s | 5:30 PM. "Still coming?" then "Yes, I'm coming", which shows as "Coming" for the employer. | A quick check before the shift. |
| 7 | 37.0 to 45.0 s | 11:00 PM, night. "Came" is marked, then four stars and rating tags. | Rate each other after the job. Pay goes from employer to worker. Never through the app. |
| 8 | 45.0 to 51.5 s | Report job, report employer, block, then the safety page. | Report or block anyone. Help is one tap away. |
| 9 | 51.5 to 60.0 s | The logo, "Work near you. Today.", and "Free · Coming soon to Kottayam". | (holds on the last frame) |

The short tall video uses scenes 1, 2, 3, 5, 8 and 9.

## Detailed version (18 scenes)

It covers everything in the short version, plus these:

| Scene | Feature shown | Words |
|---|---|---|
| Checked | A new employer's first job waits ("Checking") until the team approves it ("Live"). | New employers are checked before workers see them. |
| Filters | Day, type of work, pay ("at least Rs 600") and distance. | Filter by day, work, pay and distance. |
| Contact | Call and WhatsApp buttons appear once a worker is confirmed. | Call or WhatsApp once you're confirmed. |
| Rescue | Anu can't come, so Binu moves up from backup automatically. | Someone cancels? Your backup moves up by itself. |
| Fair cancelling | Free a day or more before. Noted on record at 8 to 24 hours. 25% of the day's pay at 2 to 8 hours. 50% under 2 hours. The payment is capped at Rs 300. | Plans change. Late cancels are paid for. |
| Paid | "Did Hotel Meenachil pay you?" with "Yes, I was paid". | Pay goes hand to hand. Never through the app. |
| Reliability | "Good standing", jobs done, no-shows, and "Marked absent by mistake? Dispute it." | Show up, and it shows. |
| Two modes | The "I want work" and "I need help" switch, in lime and blue. | One app. Find work or hire, switch any time. |
| More | Works offline, big text, job alerts, 18 and over, delete anytime, always free. | And the small things that matter. |

The detailed tall video uses: opening, posting, feed, filters, applying, rescue, fair cancelling, rating, paid, safety, more, and the ending.

## Music (free licences; the credit goes in the video description)

| Track | Artist | Licence | Feel |
|---|---|---|---|
| Clockwork | Soularflair | CC BY 4.0 | precise plucks, ticking clock, calm |
| Eunoia | Nihilore | CC BY 4.0 | dreamy synth plucks, cinematic |
| Wallpaper | Kevin MacLeod | CC BY 4.0 | light, playful groove |
| Between Moments | HoliznaCC0 | CC0 (no credit needed) | warm, laid-back hip hop |

Suggested: **Clockwork**. It still has to be downloaded, and that needs your OK.

## Files
- Stills: `out/board-short-wide.png`, `out/board-short-tall.png`, `out/board-full-wide.png`, `out/board-full-tall.png`
- Silent previews: `out/preview-*.mp4`
- Source: `film.py`. Run `--cut short` or `--cut full`, adding `--tall` for the tall shape.
- Tool: Cinetic Studio 3.1 (MIT licence), in `vendor/cinetic`. It is not saved to git.
