# D34 reframe: from one CBO letter to the range of CBO estimates

December 7, 2026. Reviewed: Reviewer2 ruling 15, approve with changes, all must-fixes applied. Owner asked to step back after the compendium (`docs/research/results/d34_working_notes/cbo_ptc_estimates_compendium.md`, `5ee38f7`). No run, no parameter change.

**Why.** D34 has measured PROMPT against one projection, CBO letter 60437 (June 2024), the same letter whose insured (+3.4M) and employer (-3.5M) figures the model's response was fitted to (D17, D72). CBO is a projection, not data, and its own estimates for the same policy differ by vintage. Measuring a "gap" against one of them, then testing explanations for that gap one by one, risks chasing a single number. This reframe was written after the compendium's figures were seen; the yardstick is fixed here, before the next run.

**What the other estimates show (permanent enhanced credits, compendium, conversions derived there).**

| | Deficit, $B per year at 2026 premiums | Insured gain (M) | Deficit per newly insured [derived] |
|---|---:|---:|---:|
| CBO 58313 (2022) | 24.5 | 2.2 (window average) | about $11,100 |
| CBO 60437 (2024), steady state | 32.6 | about 4.0 (2028-34, Dec 2024 mirror) | about $8,100 |
| CBO 61734 (Sep 2025), steady state | 28.4 | 3.6 (2028-30 average 3.63) | about $7,800 |
| PROMPT d72, CY2026 | 40.8 (net federal) | 3.39 | about $12,000 |

- **Definitions.** PROMPT's net federal cost is the PTC change plus the Medicaid change minus the revenue gain from wage substitution, on and off budget (`ledger_compute()`, `choice_model/R/18_ledger.R:471`; `ledger_tax_rate()` includes employee and employer FICA, so OASDI is in). That matches CBO's deficit concept. Offsets line up: PROMPT's Medicaid minus wage-substitution net is -$7.8B; CBO 60437's Medicaid, wage substitution and penalties come to -$7.9B a year at 2026 premiums. The net gap is the gross PTC gap (48.6 against 39.4). PROMPT omits BHP and section 1332 pass-through (60437: about +$1.7B a year) and CBO's "other" (about -$1.3B a year); these roughly cancel.
- **Conversion caveat.** The 2026-premium column uses the compendium's index from CBO's July 2026 baseline (62539 Fig 18). It is a heuristic, least reliable for 2022. 58313 is at 2022 prices, the least reliable conversion; its row is context, not a yardstick. All rows use actual premium growth, so the 2024 vintage's 2026 level gap (ruling 14: s = 0.85 to 0.92) is not removed. 60437's $335B includes about $10B of TCJA-expiry interactions.
- **Coverage target.** 60437's +3.4M is a ten-year average that includes a zero year (CY2025). CBO's December 2024 letter gives 3.8M over 2026-2034 (3.4 x 10/9) and a damped first year, so its steady state is about 4.0M; 61734's is 3.6M. PROMPT, fitted to 3.4M, sits below every steady-state CBO figure.

**Reframed question.** PROMPT's net cost is above every CBO vintage: 1.25 times 60437's steady state and 1.44 times 61734's. Its coverage gain is fitted to 60437's diluted 3.4M, so it is below both steady-state figures by construction (it is above 58313's 2.2M). The D34 question becomes: **why is PROMPT's net cost 1.25 to 1.44 times CBO's steady-state range when its offsets match CBO's?** Cost per newly insured (about 1.5 times CBO's, matched years) is reported beside it; up to 44% of that ratio's log is the fitted denominator. The tested quantity is the cost ratio, read against the CBO range, not a dollar gap to one letter.

**What this changes.**
1. **Yardsticks.** Net cost and gross PTC, against the 60437 and 61734 steady-state range, is the headline. Credit per new enrollee by income band, where printed, uses both 60437 Table 3 (2024) and 58313 Table 3 (2022, never examined); the change between them mixes CBO revisions with a 2022-to-2024 price change; at 400%+ price dominates (ruling 10), so 58313 is read below 400% only until a price bridge exists.
2. **Below-400% credit-vintage check (`d675e9e`): run as registered, merged with the PY2024-price bridge into one `prem_scale` grid under a dated addendum.** The table's conversions do not remove the vintage level gap, so vintage bears on the range, not only on 60437.
3. **Priority moves to the numerator at 400%+.** The $6.34B credit term at 400%+ (credit per enrollee about 1.9x CBO's) and the PY2024-price bridge (ruling 1 item 4) are the next candidates, the credit term only after the price bridge, since credit above 400% is the most price-elastic term, each pre-registered under D28.
4. **Coverage target: flagged, not changed.** Whether d72 should target a steady-state insured gain of about 3.6 to 4.0M instead of the diluted 3.4M, jointly with the employer (-3.5M, also diluted) and S.3385 targets, is an owner decision (it extends D40). The per-insured ratio is not evidence for it. No refit under D34.

**What this does not change.** No parameter, default or fixture. The completed tests stand as registered. D34 stays open.
