# Designer review: `aca_credit_overshoot.html` against committed D34 results

2026-12-07. Checked the 10-slide deck against `aca_ptc_reconciliation.md`, `aca_cms_stock_test_results.md`, `conductor_trace_read.md` and `reviewer2_ruling_1.md`. The deck now lives at the repo root (`aca_credit_overshoot.html`). Every number on slides 1 to 8 matches the reconciliation memo ($48.55B, $102.11B to $150.66B, $38.05B, $10.51B, $34.24B and $14.31B on ten years, $2.64B and $45.91B, 6.66M, $5,215 vs $2,692, $8.37B and $2.14B, the count and credit-per-person table). The 350% FPL rates (9.96% and 7.25%) match `00_params.R`. I ran no R.

## Applied (stale wording contradicted by the committed files)

| Slide | Was | Now | Basis |
|---|---|---|---|
| 9, closing paragraph | "The gap remains an open diagnostic because those checks establish that the totals add up, while the price and enrollment inputs still need comparison with external evidence." | "The archived accounting matches the ledger, so the totals add up. Since then, a trace of the credit terms and a held-out test against CMS enrollment data have checked parts of all three. The hypotheses slides show where each stands. D34 remains open." | Trace (`fcdccdd`) compared price with KFF; stock test (`9f1b9c6`) compared enrollment with CMS PY2024 |
| 10, footnote | Plan presented as not yet run | Added: "This plan ran as the D34 credit-term trace (commit `fcdccdd`); all 40 guards and identities pass." | `conductor_trace_read.md` |
| 11 (new), hypothesis 1 | Tracker: "Price about 7% above KFF PY2026" | Slide adds "(KFF figure not yet verified)" | `conductor_trace_read.md` item 4 and `reviewer2_ruling_1.md` 3(a) both call the KFF $625 an unverified recollection |

## Proposed, not applied (need a Conductor ruling)

1. **Slide 1, last line.** "The biggest clue is how much credit each additional enrollee receives." Still true against CBO, but the leading explanation is now composition (hypothesis 2). Proposed: add "The leading explanation so far is who enters, not the credit formula."
2. **Slide 7 title** says the model adds *fewer* higher-income enrollees than CBO, while the stock test says the model stock has *more* 400%+ people than CMS. Both are right on different yardsticks, but a reader will see a contradiction. Proposed footnote: "Fewer than CBO's 3.5 million. CBO's increase itself exceeds the whole observed PY2024 400%+ stock."
3. **Slide 9, first bullet** ("The benchmark premium could be too high"). The trace puts the level excess at about 7% at most, worth roughly 10% of the high-income mean. Proposed: append "The trace puts the excess at about 7%, too small to explain much."
4. **Slide 10 title** "Trace the gap before changing the model" now describes a completed step. Proposed: "How the trace was set up".

## Open factual questions

- **Hypothesis 6, "about $24 per person".** I could not find this figure in the four committed files above. Please confirm its source (trace output?) before the slide is shared.
- **Tracker, hypothesis 1** states the 7% KFF comparison without the "unverified" caveat that the trace read and Reviewer2 both attach. Suggest updating the tracker to match.
- **Repo-root `index.html`, outside this task.** Line 109 says new enrollees above 400% are "older people"; line 282 says "they are older, and 2026 prices run above the 2024 prices CBO used". Reviewer2 ruling 1 (3b) says "too old" is not supported by the stock test and the model stock is younger than observed. Line 253 gives $3,271 vs $5,740 per entrant above 400%, a different vintage from the reconciliation's $2,692 vs $5,215. These may need a refresh.

## Maintenance note

The Hypotheses slide (11) and Next tests slide (12) are plain HTML with a comment block explaining the status classes. Update `hypothesis_tracker.md` first, then edit the matching row: change the status text and its `st-*` class together, and move `class="lead"` if the leading hypothesis changes.

## Conductor rulings (2026-12-07), applied

1. All four proposed wording changes (slides 1, 7, 9, 10) applied as written above. Slide 10 index label now reads "How the trace was set up".
2. Hypothesis 6 "$24 per person": source is `reviewer_ruling_3.md` ("The cap removes $24 per person across all tiers"). Cited on slide 11; evidence cell now "Reviewer ruling 3; stock test P3".
3. KFF figure verified in `confounders_verified.md` ($477 in 2024, $625 in 2026, age 40). "Not yet verified" removed; slide 11 row 1 now follows the updated tracker row ($671 vs $625 a month; benchmarks rose 31% from 2024 to 2026).
4. `index.html` lines 109, 253 and 282 left untouched; the Conductor will raise them with the owner.

## Sync after the expiration contrast (2026-12-07)

Slides 11 and 12 synced to the updated tracker. Row 2 keeps "Tested, leading" and adds the expiration-contrast result; row 8 is now "Partly tested, a lead" with a new `st-lead` tag (amber outline, white fill). Slide 12 lists the tracker's four next tests (the PY2024 rerun marked as in reserve) and a "Done so far" line. `aca_expiration_contrast_results.md` is cited on both slides; slide 12 cites Reviewer2 ruling 3 for the next test.
