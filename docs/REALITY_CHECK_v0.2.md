# Reality Check v0.2: Stage 1 Plan (Find My Work, Kottayam pilot)

Reviewer: skeptical gatekeeper, second pass. Date: 2026-11-21.
Read in full: REALITY_CHECK.md (v0.1), DECISIONS.md (D1 to D17, see 1.1), PRODUCT_SPEC.md v0.2, BACKLOG.md v0.2, UX_FLOWS.md v0.2, ARCHITECTURE.md v0.2, sql/01 to 07. SECURITY_REVIEW.md and DEFERRED_MALAYALAM.md were not re-read line by line; they were only cross-checked through ARCHITECTURE section 11 and grep.
Method: document and SQL reading only. **Nothing was executed.** No SQL was run, no app exists, no screenshots exist, and none are claimed. Where I say "bug" for SQL it is a reading-based finding (PostgreSQL typing and constraint rules), labelled definite or likely. Verify by running S0.

---

## 1. Verdict

**NEEDS WORK, but close.** The v0.1 problem (four docs contradicting the decisions log) is mostly gone. What remains is smaller and more dangerous: **DECISIONS.md gained D17 at 14:46, after the docs and SQL were finished (14:32 to 14:44), and the SQL and several docs do not implement it.** On top of that, the unexecuted SQL contains at least three definite logic or typing bugs that will stop sign-up, employer cancellation and re-applying. These are cheap to fix. Slice 0 is the right place to find SQL defects, but it is the wrong place to discover that the documents disagree about what the tests should assert.

Do not start S0 until the "must fix before S0" list in section 7 is done. It is about one day of document work.

### 1.1 The D17 timing problem
DECISIONS.md D17 ("go with defaults") is authoritative and was written after the revision. It resolves 15 open items. Docs that still say "founder to confirm" or "pending" on those items: SPEC 5.9, 5.4, 13; BACKLOG decisions table; UX section 12 (Q1 to Q10); ARCH 12.1; DECISIONS "Still open" line 60. Worse, several D17 rulings are contradicted by the SQL (28 h prompt, swap to Standby with no penalty, compensation contact). See section 3.

---

## 2. Status of every v0.1 finding

Legend: Fixed / Partly / Not fixed / Deferred (consciously, per D14, acceptable). Evidence is doc and section.

### A. Contradictions (C-01 to C-13)
| ID | Status | Evidence and residue |
|---|---|---|
| C-01 D5 English | **Fixed** | SPEC F6 and changelog; BACKLOG rule 4, S1 last AC; UX changelog, S01 retired, 4.2; Malayalam content moved to DEFERRED_MALAYALAM.md. Screening of Malayalam/Manglish text kept (SPEC F6, 06 seeds). |
| C-02 D9 backups | **Fixed** (one residue) | SPEC F19, F45; BACKLOG S4 "Acceptance: accept and backups" (N=2, B=1, 3 accepts); UX 2.10 replaced auto-reject with "stay Pending"; UX 2.11 and K16/K17; D9 split across S4/S5b/S6. Residue: UX 2.9 and Q7 default Backups to 1 for any N, D17 says 1 only when N is 3 or more (see 3.9). |
| C-03 D6 worker cancel | **Fixed** (one residue) | BACKLOG S4 "worker cancel (D6)"; UX K13 and 24 h split (was 12 h); SQL `withdraw_application`. Residue: UX K13 excuses by reason, ARCH/SQL excuse once per 30 days and the RPC takes no reason (3.7). |
| C-04 reliability formula | **Partly** | BACKLOG S6 now uses the ARCH weights and fixtures; UX section 5 states and ladder match D13. Still wrong: SPEC F24 names bands "Reliable / Some cancellations" (D17 says only New and Low reliability); S6 AC has no fixture for excused cancels or unconfirmed swaps. |
| C-05 D3 paid / D7 gate | **Partly** | "I was paid" is now built everywhere: SPEC F40, BACKLOG S6, UX K14, SQL `confirm_paid`. But SPEC 5.4 and BACKLOG S6 still gate rating on "Yes or day 3" while D17, ARCH 4.7, SQL `submit_rating` and UX 2.15 allow rating after completion regardless. Two incompatible rules in the authority chain. |
| C-06 contact window | **Fixed** for the 48 h rule | One definition in SPEC section 6, ARCH 2.4, SQL `get_contact`, UX section 8, BACKLOG S4 boundary tests. New carve-outs not in SPEC section 6 (3.5, 3.6). |
| C-07 completion timing | **Fixed** | D11; SQL `complete_job` (from end_at), `run_job_lifecycle` (+24/+48/+72 h); BACKLOG S5a; UX 7.1 and 7.2. |
| C-08 rating window | **Fixed** | 7 days in SPEC F23, BACKLOG S6, ARCH 4.7, SQL. |
| C-09 OTP timing and limits | **Partly** | Resend 60 s everywhere (SPEC F1, UX 2.1, ARCH config.toml). Per-phone attempt limit is no longer promised in BACKLOG S1; ARCH 3.9 gates it on a hosted test (T-AUTH-1), fine for the local phase. Residue: UX 3.7 says code expires in 5 min and shows "5 attempts"; ARCH 3.9 says 180 s. |
| C-10 posting limits, first post | **Partly** | One table now (SPEC F30, ARCH 7.1, BACKLOG S2) and the hand-onboarded cohort skips review. Residue: SPEC F16, BACKLOG S2 and UX 2.9/Q21 still say 2 h lead for everyone, D17 and ARCH say 120/60 min (3.8). BACKLOG names a `skip_first_review` flag that does not exist in the DDL; ARCH uses `verification_level='verified'` via `admin_verify_employer`, which is not among the three S8 admin functions (4.3). |
| C-11 DOB | **Fixed** | SPEC F3, UX S05 (apply sheet never asks), BACKLOG S1, SQL `complete_onboarding`. |
| C-12 alerts/repost | **Partly** | Alerts hidden (UX 2.3, K11/K12 flagged). Repost is still live in UX (1.3 Post tab "repost", E04, 3.4 step 8) while SPEC F17 and section 12 defer it. |
| C-13 small mismatches | **Mostly fixed** | Page 20, feed order day then distance, "tap Apply then Send", 7-day deletion grace, email-off statement, withdraw listed once: all aligned. Backups default resolved by D17 (UX still off, 3.9). Pay filter semantics: UX K04 "stated amount, all pay types", BACKLOG S3 says "compares the right pay type": still ambiguous. |

### B. Features with no backing (B-01 to B-11)
| ID | Status | Evidence and residue |
|---|---|---|
| B-01 map provider | **Partly** | Seeker map deferred (SPEC F8, UX 2.4). Employer pin picker still needs a provider; BACKLOG lists it "before S2" but E01 (employer profile with pin, `upsert_employer_profile` needs lat/lng) is in **S1**. Needed one slice earlier than stated. |
| B-02 share deep link | **Fixed** | Plain-text share only (UX Q18, 3.3). |
| B-03 K07 job history | **Fixed** | UX K07 "No job history list". |
| B-04 pay hints | **Fixed** | Static chips (UX 2.9), warn-not-block floor (BACKLOG S2). The "admin flag is set" half has no SQL in `post_job`. |
| B-05 photos | **Partly** | Deferred in SPEC section 12, BACKLOG, D17. Still alive in UX (K01 "photo (optional)", 2.10 "photo appears after acceptance", 3.1 step 9, 4.5, Q17) and `post_job` accepts `photo_path`. |
| B-06 undo | **Fixed** | UX 2.10 states it is a 5 s client-side delay. |
| B-07 missing D9/D3 UI | **Fixed** | UX 2.11 to 2.16, K13 to K18, E14 to E17, 10.4 battery primer. Small residue: no screen for `list_my_contact_reveals` ("who got my number", ARCH 3.6.7). |
| B-08 client architecture | **Partly** | Now an S0 deliverable (BACKLOG S0 "conventions file for agents"). Acceptable, but nothing exists yet. |
| B-09 trust badge | **Fixed** | UX 2.6 and 4.5. |
| B-10 safety gaps | **Fixed** | Household allowed approximate-only (D17, SQL `fuzz_point`), seeker photos off, profile text screened (`screen_text` on business name and address). |
| B-11 reference data | **Partly** | 06_reference_data.sql seeds categories, areas, tags, rules. Coordinates unverified (stated). Category list does not match SPEC section 7 (3.14). Owner "founder / native speaker" still unnamed. |

### C. Scope and slices (S-01 to S-07)
| ID | Status | Evidence and residue |
|---|---|---|
| S-01 sizing | **Fixed in form, doubtful in substance** | BACKLOG "Estimates and order". Arithmetic checks (low ends sum to 59, highs to 95). Plausibility in section 5. |
| S-02 S1 hides bootstrap | **Fixed** | S0 added with its own exit test. |
| S-03 S5 is two slices | **Fixed** | S5a and S5b. |
| S-04 S3/S4 heavy | **Partly** | Map deferred. S4 still carries apply, accept, backups, worker cancel, un-accept, contact, location, T1 to T6, and is 9 to 15 days. |
| S-05 forward references | **Partly** | Claim "each slice depends only on earlier slices" is not true. See 4.2. |
| S-06 DoD too heavy | **Fixed** | Tiered DoD with milestone gates. But the finish gate still demands "light and dark" screenshots (UX 11.6) while dark theme is deferred. |
| S-07 non-code after code | **Deferred, acceptable** | D14 plus BACKLOG "Before real pilot" with lead times and start offsets. |

### D. Acceptance criteria (AC-01 to AC-13)
| ID | Status | Evidence and residue |
|---|---|---|
| AC-01 metric definitions | **Partly** | SPEC section 10 now has formula, denominator, minimum n. But M10 (feed fetches) and M11 (unaided first post, step drop-off) cannot be computed from the database as claimed: no table logs feed fetches, no "unaided" flag column exists, analytics is opt-in off. |
| AC-02 attendance dependency | **Fixed** | M5 "attendance-marked rate", rule that M4 is invalid if M5 under 70 %, D11. |
| AC-03 sample sizes | **Fixed** | Min sample column and the small-sample decision rule. |
| AC-04 launch density | **Fixed** | BACKLOG "Launch-week targets" row. |
| AC-05 performance | **Fixed** | SPEC section 9 (profile, 1,000 jobs, p95 32 ms). The "named low-end phone" is still not named. |
| AC-06 S1 ACs | **Fixed** | Test OTP, DB assertion for grid snap. |
| AC-07 post time | **Partly** | Measured in S4 walkthrough. BACKLOG target "under 90 s" vs UX/SPEC "about a minute / under 60 s". |
| AC-08 edit ACs | **Fixed** (design) | BACKLOG S5a edit block. `edit_job` and `respond_job_edit` bodies do not exist, and no cron expires the 12 h re-confirm. |
| AC-09 D9 ACs | **Fixed** | S4 backup ACs, S5b still-coming, S6 credit. |
| AC-10 deletion ACs | **Fixed** | S7 including completeness scan and OTP re-auth. |
| AC-11 reference data TTL | **Dropped** | Moot with the admin SPA deferred. |
| AC-12 held SLA copy | **Fixed** | "usually within a day". |
| AC-13 analytics | **Fixed** | SPEC section 9: server-side truth, analytics opt-in. See AC-01 for the gap this leaves. |

### E. ARCHITECTURE defects (E-01 to E-07)
| ID | Status | Evidence and residue |
|---|---|---|
| E-01 backups impossible | **Fixed in design, unexecuted** | ARCH 2.2/4.2; SQL `apply_to_job` (JOB_FULL only when backups full), `nearby_jobs` (`standby_open`), 02 feed indexes `in ('open','filled')`; T-E01. |
| E-02 no-show CHECK | **Fixed in DDL, unexecuted** | 02: `applications_period_when_booked` and the exclusion constraint both include `no_show`; `complete_job` no longer touches the period; T-E02. A different CHECK now breaks re-apply (3.12). |
| E-03 same-day reminders | **Fixed in design, unexecuted, with a new conflict** | Absolute due times in `schedule_application_reminders`; T12b/c. Table (ARCH 4.1) and function disagree for leads of 12 to 24 h, and D17 sets 28 h (3.1). |
| E-04 unmarked attendance | **Fixed per D11** | Auto-complete +72 h, no events, no ratings. A deliberate departure from my v0.1 suggestion; acceptable and measured by M5. |
| E-05 "precise" overstated | **Partly** | Appendix A and 5.2 mark W versus S honestly. About 36 RPC bodies plus about 12 admin RPCs are still signatures only. Bodies that exist are still unexecuted and contain bugs (section 6). |
| E-06 buckets | **Partly** | Three different segment sets now: UX K08 (Pending, Confirmed, Standby, Done, Closed), SPEC F13 (four, Standby as chip), ARCH 2.3 (five, different names). Client mapping work, low risk. |
| E-07 raw counts | **Fixed** | SPEC F18, ARCH 3.7, UX 2.10 and 5. |

### F. Over-engineering table
**Mostly fixed in SPEC section 12 and BACKLOG** (admin SPA, seeker map, saved searches, templates, photos, T7 to T13/T15, captcha, export, deep link). **Not synced into UX_FLOWS**: dark theme (10.2, 11.6), intro cards S02 (3.1), data saver and theme in S11, offline write queue "survives restart" (3.5), repost (E04), photos. SPEC says it wins on product behaviour, so an agent following UX will build deferred work. Counted as Partly.

### G. Launch blockers (L-01 to L-09)
| ID | Status | Evidence |
|---|---|---|
| L-01 entity | **Deferred (D14)** | BACKLOG "Before real pilot" row, lead 1 to 4 weeks. |
| L-02 DLT | **Deferred (D14)** | Row exists; name now decided (D10), "confirm final enough". |
| L-03 captcha | **Fixed** | Decided off, accepted risk (SPEC 5.6, ARCH 3.9). |
| L-04 iOS | **Fixed** | D16 Android first, iOS row. |
| L-05 legal | **Deferred (D14)** | Row lists the counsel questions including Malayalam notice. |
| L-06 stores | **Deferred (D14)** | 3 to 4 weeks listed, closed-test clock noted. |
| L-07 budget | **Partly** | A "cost sheet" task row; no figures. |
| L-08 single-person ops | **Partly** | Hours 9 to 9 set; backup admin still unnamed. |
| L-09 English-only signal | **Partly** | M11 defined, but not computable (AC-01). |

v0.1 section 4 "minimum changes" items: 1 (decisions) done via D14 to D17; 2 deferred; 3 mostly done (this review finds the D17 gap); 4 done in design; 5 done; 6 mostly done; 7 done; 8 deferred into S0; 9 done; 10 done (sizing) / partly (cost); 11 not yet (it is S0).

---

## 3. New contradictions (docs against docs, docs against SQL)

Authority order is DECISIONS (incl. D17), then SPEC, then UX/ARCH. "SQL" means docs/sql. Severity: H = will make an agent build or test the wrong thing; M = rework in a slice; L = tidy.

| # | Sev | Topic | Conflict | Fix |
|---|---|---|---|---|
| 3.1 | **H** | "Still coming?" timing (24 h vs 28 h) | D17: about 28 h before start. UX 2.11, 3.2, 7.1, Q3: 28 h. **ARCH 4.1 and SQL `schedule_application_reminders`: prompt at start minus 24 h, flag at minus 12 h.** SPEC F26 and BACKLOG S5b: "the day before / a set hour". Consequence of the SQL: the prompt arrives at the early/late line, so a worker who answers "I cannot come" is already in the late-cancel window. The 28 h figure exists precisely to avoid that (UX Q3). Also ARCH 4.1 table says flag = prompt + 3 h for leads 12 to 24 h, the function gives start minus 12 h. | SQL and ARCH 4.1 to 28 h (config value), make the table match the function, update T12/T12b/T12c numbers, BACKLOG S5b to "28 h before start". |
| 3.2 | **H** | Accepted late: skip or immediate | SPEC F26 and BACKLOG S5b: day-before prompt is **skipped** if accepted under 24 h before start and an immediate reminder replaces the 3 h one. ARCH/SQL: prompt **immediately at acceptance** for any lead under the threshold. UX: "workers accepted later get a normal reminder instead". | One rule. D17 plus UX imply: lead under 28 h gets a plain reminder, not a Still-coming prompt. But then the new-employer gate (3.5) has no way to open. |
| 3.3 | **H** | Cancel early/late split | 24 h everywhere (D6, SPEC 5.8, UX K13, SQL `< interval '24 hours'` is late, exactly 24 h is early). Employer tiers `>= 24` is tier 0. | Consistent. No action; the boundary tests in BACKLOG S5a cover it. |
| 3.4 | M | Contact window | 48 h after `end_at` consistent in D8, SPEC 6, ARCH 2.4, SQL, UX 8. **Carve-outs outside SPEC section 6** ("there is no other window anywhere"): (a) exact address ends at end plus 6 h in SQL (`exact_after_end_hours`), SPEC 5.11 and BACKLOG S4 say "inside the contact window"; (b) D17 compensation contact (3.6); (c) new-employer gate (3.5). | Add (a) to (c) to SPEC section 6 as the explicit list of exceptions, or align the 6 h to 48 h. |
| 3.5 | **H** | New-employer reveal gate (D17) | D17 and ARCH 2.4/`get_contact`: an unproven employer sees a worker's number only after the worker taps "Yes, I'm coming". SPEC F22 and section 6, BACKLOG S4 contact ACs, UX 2.10 ("Confirmed cards show Call and WhatsApp") and UX section 8 ("both sides see the other's number from that moment") say reveal on acceptance. No screen lets a worker tap Yes at acceptance; the only surface is the day-before prompt (S5b). Consequences: S4's contact ACs and the S4 milestone walkthrough with real, unverified employers cannot demonstrate a reveal; a job booked 3 days ahead has no contact until the prompt. `confirm_attendance` exists in SQL but is built in S5b UI. | Decide: add a "Confirm you are coming" button on K09 at acceptance (S4), or set the pilot cohort to `verified` in seed and say so in the S4 ACs. Document the gate in SPEC section 6 and BACKLOG S4. |
| 3.6 | **H** | Compensation contact (D17) | D17 and UX K15/Q1: worker and employer keep each other's contact until compensation is settled or 7 days. SQL `get_contact` returns `NOT_ACCEPTED` for `job_cancelled`; no exception coded. SPEC 5.8 and BACKLOG S5a are silent. | Add the exception to `get_contact`, SPEC 5.8/6, S5a AC with a test. |
| 3.7 | **H** | Un-accept consequences | D17: worker no penalty; swapped-out unconfirmed worker **goes to Standby with no penalty**. UX 2.11/E17/Q4, BACKLOG S5b: Standby, no penalty. **ARCH 2.3/4.4/4.3 and SQL `unaccept_worker('unconfirmed')`: status becomes `released`, plus an `unconfirmed_swap` event with weight 1.0 (a scored penalty).** Also UX says swap is available "at any time when a backup exists"; SQL requires `unconfirmed_flagged_at` to be set first. SPEC 5.9 and BACKLOG S4/S5a say "a note is logged on the employer record" for the 24 h-or-more case; SQL writes no incident at tier 0 (and the incidents table CHECKs tier 1 to 3). BACKLOG S4: "under 24 h: S4 blocks it, use Cancel job"; SQL has no such block and UX E14 allows it (a block forces cancelling the whole job to remove one worker). | Pick D17: remove `unconfirmed_swap`, move the worker to a standby state (needs a transition and a place in the queue), drop `w_swap`, fix ARCH 4.3 weights and fixtures, fix the S4 un-accept AC. |
| 3.8 | M | Posting lead time | D17: 120 min new, 60 min trusted. SQL and ARCH 7.1: yes. SPEC F16, BACKLOG S2 AC, UX 2.9 and Q21: "at least 2 hours" for everyone. | Edit SPEC F16, S2, UX. |
| 3.9 | M | Backups default | D17/ARCH/BACKLOG S2: B=1 when N is 3 or more. UX 2.9 mock and Q7: default 1 always. Also new-employer limit `needed + backup <= 5` (SQL, ARCH): the default N=5, B=1 sums to 6 and is rejected with `NEW_EMPLOYER_LIMIT`. SPEC F30 says "Needed at most 5". | UX to N>=3 rule; decide whether the cap counts backups; align SPEC F30. |
| 3.10 | **H** | Rating gate | D17: ratings open after completion, paid is a trust signal only, D7 wording changed. ARCH 4.7, SQL, UX 2.15: same. **SPEC 5.4 and BACKLOG S6 still implement "Yes, or day 3" and call it a pending founder decision (SPEC 13.4, BACKLOG decision 3).** | Rewrite SPEC 5.4 and S6 AC, delete the open questions. |
| 3.11 | M | Reliability labels | D17: employers see only "New" and "Low reliability". SPEC F24: "Reliable", "Some cancellations", "Low reliability", "New". ARCH 3.7: new/good/low. UX 5: no tag for good standing. | SPEC F24. |
| 3.12 | M | Worker excuse rule | D17 and ARCH: first cancel in any 30 days is excused (early or late). UX K13: excusal by **reason** (job details changed, unsafe, emergency flagged). SQL `withdraw_application(p_application_id)` takes no reason, so the reasons cannot be stored or honoured. BACKLOG S4/S6 do not mention the 30-day excuse and the S6 fixtures omit it. UX K17 "promoted worker may decline free within 2 h" has no SQL either. | Add `p_reason` (or accept the 30-day rule only and remove the reason promises from UX); add S6 fixtures. |
| 3.13 | M | Compensation base and settlement | D17 and SQL: `pay_min_inr`, hourly times at most 8 h, cap 300. SPEC F42 and BACKLOG S5a: "rate x job hours" (no 8 h cap). D17 and UX Q6: unanswered "received" auto-settles after **7 days**; BACKLOG S5a and ARCH 4.4: founder resolves after **14 days**; SQL has no auto-settle and no cron for it. UX says pay is a fixed amount (no ranges) while the schema keeps min and max. | Align text to D17; add the auto-settle cron or drop the promise. |
| 3.14 | L | Categories | SPEC 7 and UX icons: catering/waiter, kitchen helper, workshop assistant, automotive helper, shop assistant, delivery, event staff, loading, farm, cleaning, other. SQL 06: catering, restaurant, farm, construction, loading, retail, event, cleaning, delivery, workshop, other. | One list. |
| 3.15 | L | Same-day rescue trigger | UX 3.8 and SPEC wording: under 8 h. SQL: any tier 1 or above (under 24 h). UX: strip lasts to start plus 6 h and lists jobs "within 12 h if late evening"; SQL window ends at IST midnight. UX/BACKLOG: push even when 0 jobs ("we will tell you"); ARCH 4.5/SQL: no push when count is 0. | Choose one. D15 text says "late-cancelled" without defining it. |
| 3.16 | L | Distance bands | UX 6 and SPEC: under 1, 1 to 2, 2 to 4, 4 to 6, 6 to 10, over 10 km. D17 and SQL: uniform 2 km bands (0 to 2, 2 to 4, ...). | Client renders SQL bands, edit UX 6. |
| 3.17 | L | OTP expiry | UX 3.7: 5 min. ARCH 3.9: 180 s. | Local test OTP unaffected; fix before hosted. |
| 3.18 | L | Late-cancel record window | UX K05: "Late cancels (90 days)". ARCH 3.7 and `refresh_employer`: 180 days. | Align. |
| 3.19 | L | Paid reminder timing | UX 8: first reminder at completion plus 24 h (inside the contact window). SPEC F26, BACKLOG S6, 05 cron: plus 3 days (after the window closes at end plus 48 h in most cases). | Align to UX or accept the weaker version. |
| 3.20 | M | UX contains deferred scope | Photos, dark theme, intro cards, data saver, theme setting, offline write queue, repost picker, "Share job" button, `Alerts` copy: all present in UX, all deferred in SPEC section 12 and D17. The UX changelog claims alerts and share are "marked deferred", which is true only for those two. | UX pass: tag every deferred element "not in pilot". |
| 3.21 | L | Test OTP | Consistent: D14, SPEC F1, BACKLOG S0/S1/S7, UX 2.1, ARCH 8.2 with 9 numbers matching the seed list. Only caveat: the config.toml key names and the need for a dummy SMS provider block are marked "verify". | None. |

Items checked and found **consistent**: cancel early/late 24 h; contact end plus 48 h; rating window 7 days; headcount arithmetic of D9 (S4 AC and SQL agree); employer cancel tiers 24/8/2 h with 25/50 percent and Rs 300 cap (SPEC, UX example Rs 200 and Rs 300, SQL `comp_amount`, 06 config); reliability fixtures (I recomputed all eight golden values from the formula: correct); data-backup defaults (local dump script in S0, 14-day retention before pilot in SPEC 5.12, BACKLOG, ARCH 6.4); D11 timings; page size 20.

---

## 4. Slice order against architecture dependencies

### 4.1 Function availability by slice
| Slice | Needs | In DDL? | Verdict |
|---|---|---|---|
| S0 | all 6 migrations, T1 to T6, E-02 test | Bodies written, never run | OK; first runs will fail (section 6). |
| S1 | `accept_terms`, `complete_onboarding`, `upsert_*`; `set_active_mode`, `update_profile` | W, W, W; S, S | OK (two bodies built in slice). Needs vault secret `phone_pepper` (no SQL creates it). |
| S2 | `post_job` | W | OK. Employer verification to skip first-post review: `admin_verify_employer` is S and not in S8's list. |
| S3 | `nearby_jobs`, `get_job` | W, S | OK. |
| S4 | `apply_to_job`, `decide_application`, `withdraw_application`, `get_contact`, `get_job_location`, `unaccept_worker`; `list_applicants`, `my_applications` | W x6; S x2 | OK for SQL. ACs reference things from later slices (4.2). |
| S5a | `cancel_job`, `complete_job`, `mark_attendance`, `run_job_lifecycle`, compensation RPCs; `edit_job`, `respond_job_edit`, `repost_job` | W; S | `edit_job` is the largest unwritten body (M-10); no cron for the 12 h re-confirm; no auto-settle cron. |
| S5b | crons (W), `register_device`, notifications RPCs (S), Edge dispatcher | partly | OK. `rate_prompt` and `paid_prompt` rows are already enqueued by `complete_job` (S5a) while their screens arrive in S6; harmless but visible in the Alerts tab. |
| S6 | `confirm_paid`, `submit_rating`, `dispute_attendance` (W); `get_ratings`, `get_public_profile`, `pending_ratings` (S) | OK | `fold_visible_ratings` is SPEC-ONLY: after 7 days a one-sided rating becomes visible by time, but nothing queues a reputation refresh for it. |
| S7 | `report_content`, `block_user`, `request_account_deletion`, `purge_user`, `admin_flag_minor` | all S | Large amount of unwritten code (purge, retention) in a 6 to 9 day slice. |
| S8 | three admin RPCs, metric views | S | M10 and M11 have no data source. |

### 4.2 Forward references still present (breaks "depends only on earlier slices")
- S4 AC "employer cancels a job, backups never penalised" needs `cancel_job` (S5a).
- S4 contact AC lists block and deletion of either side, built in S7 (can be tested by direct inserts in pgTAP, which should be stated).
- S4 contact AC for a new employer cannot pass without the worker "Yes" surface (3.5).
- S4 AC "un-accept under 24 h blocked" contradicts the S5a-complete SQL that already allows it (3.7).
- S3 lists "same-day rescue ranking (S5b)" although `nearby_jobs` implements it from S0; fine, but the S3 test should assert rank 1 for everyone.
- S2 to S7: a held first post cannot be approved without SQL console work until S8 ("approve job" lives in S8). The seed's verified employer is the workaround; say so.

Verdict on ordering: sound in sequence, with the four defects above.

---

## 5. Are the estimates plausible for a solo founder with AI agents?

Stated: 59 to 95 working days, 12 to 19 calendar weeks. Arithmetic is right. I think the range is **optimistic by about 1.5x**: expect **90 to 140 working days (roughly 5 to 7 months)** before the S7/S8 gate, if the founder is the only reviewer.
Reasons:
1. **Nothing has run.** About 160 KB of SQL is untested and I found three definite bugs by reading (section 6). BACKLOG itself adds "2 to 4 days if S0 does not apply cleanly"; realistic S0 is 10 to 15 days because it also contains Docker/WSL2 setup, the design foundation, the concurrency harness and the conventions file.
2. **Unwritten code is larger than the sizing suggests.** Roughly 36 RPC bodies plus about 12 admin RPCs are signatures only (ARCH Appendix A and 04 footer). Ten of them are deferred, about 38 are in scope, among them `edit_job`, `purge_user`, `list_applicants`, `get_public_profile`, `report_content`, `block_user`.
3. **Screen count.** UX inventory is about 49 screens (15 shared, 17 seeker, 16 employer) with custom components (11.5) and a design review per slice at 1.0x and 1.3x font scale. A hand-designed screen with all states is realistically 0.5 to 1 day including review: 25 to 45 days of the total by itself, overlapping slices but not free.
4. **Founder is the only reviewer** for UI sign-off (DoD 6), the non-author code review, and two milestone gates, and is also expected to answer every "founder to confirm" item. Single-person context switching is not in the estimate.
5. **S4 (9 to 15), S5b (7 to 11), S6 (7 to 11) look 30 to 50 percent short.** S4 holds 20 plus ACs and the concurrency suite; S5b has FCM, an Edge Function, battery-optimisation onboarding and E-03 time-travel tests; S6 has the ladder, ratings reveal races, dispute and paid flows.
6. The estimate excludes the Before-real-pilot track by design (legit under D14) but that track is 6 to 8 weeks of lead time alone and runs after S8 unless started early.

Confidence by slice: S0, S1, S3 medium; S2, S8 medium-high; S4, S5a, S5b, S6, S7 low. Recommend publishing the range 90 to 140 and tracking velocity after S1 and S2.

---

## 6. SQL read-through (NOTHING WAS EXECUTED)

Findings by reading 01 to 07. "Definite" means it follows from PostgreSQL typing or constraint rules as I understand them; "likely" means environment-dependent. All must be proven or refuted by S0.

### Definite defects
1. **05 `handle_phone_confirmed`: CASE of string literals inserted into an enum column.** `values (new.id, case when f.phone_hmac is not null then 'banned' else 'active' end)` into `profiles.account_status` (enum). A CASE of unknown literals resolves to `text`; PostgreSQL has no assignment cast from text to an enum, so the first run raises "column is of type account_status but expression is of type text". This trigger fires on every phone confirmation (and on the seed's `auth.users` inserts). **Nobody could sign up, and the seed would fail.** Fix: cast, `'banned'::account_status`.
2. **04 `cancel_job`: same class.** `insert ... select ..., case when v_emerg then 'flagged_review' else 'owed' end from applications` into `compensation_records.status` (enum). Fails at runtime for any cancel under 8 h with confirmed workers. Fix: cast. (My scan found no other CASE-to-enum inserts; the others cast the first branch.)
3. **02/04 re-apply after a confirmed cancel.** `withdraw_application` sets `cancel_kind` (early/late) and status `withdrawn`. `apply_to_job` re-applies with `ON CONFLICT ... SET status = 'pending'` and deliberately keeps `cancel_kind`. The table CHECK `applications_cancel_kind_only_withdrawn` (`cancel_kind is null or status = 'withdrawn'`) then fails with a raw 23514 error. Re-applying after a confirmed cancel is broken. Related: the unique ledger index on `(application_id, kind)` with `ON CONFLICT DO NOTHING` means a second cancel of the same application records no penalty (and still returns `excused` as true).

### Likely or environment-dependent
4. **01 baseline privileges.** `alter default privileges for role supabase_admin` and `drop extension pg_graphql` may need membership or ownership the local `postgres` migration role does not have. Verify on the real local stack.
5. **05 `nightly` cron** calls `reconcile_counters`, `apply_retention`, `kick_account_purge`, which do not exist. `cron.schedule` accepts the text, but the whole nightly transaction fails every night, including `evaluate_employer_trust`. Stub them in S0.
6. **07 seed:** `extensions.uuid_generate_v5(uuid_ns_url(), ...)` needs `uuid-ossp` and a schema-qualified `uuid_ns_url`; the seed is mostly comments (no consents, profile rows, jobs or applications), so T1 to T6 must build their own data. Vault secret `phone_pepper` is never created anywhere; `phone_hmac` then returns NULL and the age-gate failure path would hit a NULL primary key in `identity_flags`.
7. **05 `block_identity_change`** compares `email`; GoTrue may move `email` between NULL and '' for phone users. Marked verify in the file.
8. **05 `handle_phone_confirmed`** re-inserts the reliability carry on every UPDATE of `phone_confirmed_at`, and NULL `application_id` rows are not deduplicated by the unique index. Known placeholder (ARCH Appendix).
9. **06 screening regex** `(\d[\s\-\.]*){7,}` is set to hold at severity 80: a date such as "23-11-2026" or several short numbers separated by spaces will hold an honest job. Expect false positives for the 20 to 30 hand-onboarded employers.
10. **04 `nearby_jobs`** uses `now()`, not `app_private.clock()`, so feed tests cannot time-travel. `rating_window_days` and `attendance_reminder_hours` exist in config but only the latter is read; the 7-day constants are hard-coded.
11. **04 `schedule_application_reminders`** disagrees with the ARCH 4.1 table (3.1). **`record_reliability_event`** is called inside user transactions while `refresh_seeker` is async: correct by design, but `seeker_booking_block` reads `reputation`, which lags up to a minute (documented).
12. **Slice 0 test hooks:** T-E02 and T-D15 depend on `app_private.clock()`, which only works when the seed has written `runtime.env = 'local'`; seed is outline only.

### Checked and found sound by reading
Lock order (job, applications by id, per-seeker advisory lock) is applied consistently in `decide_application`, `withdraw_application`, `cancel_job`, `unaccept_worker`, `complete_job`; the promotion try-lock skip; counters changed only under the job lock; `promote_next_backup` restores `filled` correctly; plpgsql `FOR r IN UPDATE ... RETURNING` in `release_unused_backups` is valid (I first suspected it; PostgreSQL permits it); the E-02 CHECK and exclusion predicate now use the same status set; grants model (column SELECT only, catalogue-driven execute) is coherent; `nearby_jobs` column lists line up (27 inner, 26 returned); golden reliability values recompute correctly.

---

## 7. Re-grade (same six dimensions)

| Dimension | v0.1 | v0.2 | Justification |
|---|---|---|---|
| Backend design depth | B | **B** | Real improvement in design: E-01/02/03 designed out, ledgered reliability, absolute due times, lock order, tests defined. Capped at B because it is still unexecuted, has three definite bugs, about 40 in-scope bodies unwritten, and does not implement D17 on 28 h and swap-to-standby. |
| Plan integrity (docs together) | C | **B-** | v0.1's wholesale contradictions are gone (C-01 to C-03, C-06 to C-08, C-11 fixed). Residual: D17 post-dates the docs, 6 high-severity conflicts (3.1, 3.2, 3.5, 3.6, 3.7, 3.10), UX carries deferred scope. |
| Slices and ordering | C | **B-** | S0, S5a/b, estimates, tiered DoD added. Forward references remain (4.2); S4 still the risk concentrator; estimates optimistic (section 5); first-post approval and employer verification have no path before S8. |
| Acceptance criteria | C+ | **B** | Strong, testable ACs for D3, D6, D9, D11, D12, D13, D15, contact boundaries, deletion, security. Gaps: no AC for the 30-day excuse, the new-employer gate, the compensation contact exception; M10/M11 unmeasurable; S4 un-accept AC conflicts with SQL and D17. |
| Launch readiness (non-code) | D+ | **C+** | D14 makes the local-first scope explicit and the "Before real pilot" table has lead times, owners and a gate. Still no entity, no named backup admin, no cost figures, no pilot date. Acceptable for a local phase, not for scheduling a pilot. |
| Scope vs solo founder | C- | **C+** | Large cuts applied (admin SPA, map, photos, T7 to T13, captcha, iOS). But UX still carries deferred scope, D16 demands bespoke design plus finish-gate reviews per slice, about 49 screens, and the estimate is about 1.5x short. |

Overall: **C+ to B-**, up from C. No fantasy rating: nothing here has been run.

---

## 8. Final verdict and minimal fix list

**Verdict: NEEDS WORK** (narrowly; READY TO START SLICE 0 once the six items below are closed).

### Must fix before Slice 0 (documents, about one day)
1. **D17 reconciliation pass.** Edit SPEC, BACKLOG, UX, ARCH (and SQL where trivial) to D17, and delete the stale "pending / founder to confirm" text: 28 h prompt (3.1) with one rule for late acceptances (3.2); swapped-out worker to Standby, no penalty, no `unconfirmed_swap` (3.7); lead 120/60 min in SPEC F16, BACKLOG S2, UX 2.9/Q21 (3.8); backups default and the N plus B cap (3.9); rating gate in SPEC 5.4 and BACKLOG S6 (3.10); employer labels in SPEC F24 (3.11); compensation base, 7-day auto-settle (3.13).
2. **Decide how the new-employer "Yes, I'm coming" opens at acceptance** (3.5), and write it into SPEC section 6, BACKLOG S4 and UX K09. Without this the S4 reveal ACs and the S4 real-user walkthrough cannot pass.
3. **Add the compensation contact exception** to SPEC section 6, BACKLOG S5a and `get_contact` (3.6), and list all three carve-outs next to "one definition".
4. **Fix the S4 un-accept AC** to match D17 and the SQL (allowed under 24 h with D15 tiers), and drop the "use Cancel job" block (3.7).
5. **Put the three known SQL defects on the S0 checklist verbatim** (section 6 items 1 to 3, plus the missing vault secret and seed UUID function), so S0's exit test is "these are found and fixed", not "discovered".
6. **Name who can create a `verified` employer and approve a held first post before S8** (`admin_verify_employer` and approve job via audited SQL in S2), and fix the map-provider timing to "before S1" (B-01).

### Fix during Slice 0
- Fix the three definite SQL bugs; run `db reset`, pgTAP, T1 to T6, RLS matrix, and the gate queries; record "SQL verified in CI: yes/no" per function.
- Stub or write `reconcile_counters`, `apply_retention`, `kick_account_purge`; create the `phone_pepper` secret in seed; make the seed real (consents, profile rows, 3 jobs, applications, one no-show job, one owed record).
- Verify the local role can run 01 (default privileges for supabase_admin, drop pg_graphql) and the GoTrue triggers (`block_identity_change`, confirm trigger) on the actual CLI version; verify test OTP config keys.
- Decide the 30-day excuse versus reason-based excuse in `withdraw_application` (3.12) and fix the second-cancel penalty swallow.
- UX deferred-scope tagging (3.20), categories (3.14), bands (3.16), OTP expiry (3.17), segments (E-06), rescue trigger and push-when-zero (3.15).
- Replace the S0 estimate with 10 to 15 days and publish the 90 to 140 day range; record the velocity after S1.
- Add: auto-settle cron or drop the promise; 12 h edit re-confirm cron; `fold_visible_ratings`; data capture for M10 (feed-fetch log) and M11 (employer-unaided flag) or remove them from the go/no-go metrics.
- Write the conventions file (B-08), choose and record the map provider, name the low-end reference phone, name the backup admin, and write the one-page cost sheet.
- Tighten the phone-number regex in 06 before onboarding real employers.

Re-assessment: after item 1 to 6 are done and the S0 exit evidence exists (CI log of migrations applied, pgTAP output, T1 to T6 green). Until then no part of this plan is evidence-backed beyond documents.

Evidence location: this file; all source files under C:\Users\LENOVO\Desktop\app\docs.
