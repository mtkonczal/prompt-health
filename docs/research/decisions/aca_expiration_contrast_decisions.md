# D34 expiration contrast, PY2025 to PY2026: design decisions

December 7, 2026. Follows the PY2024 stock test (`9f1b9c6`, revised `9e828df`) and Reviewer2 ruling 1 section 4. The enhanced premium tax credits expired after 2025. The observed change in marketplace plan selections from PY2025 to PY2026 is the only observed policy contrast at 2026 prices, so it removes the price-vintage problem that limits the stock test. It is a test of the size of PROMPT's response, not of its level.

**Status of the data: previously inspected, not held out.** PY2025 and PY2026 state-level OEP files were tabulated in `choice_model/validation/oep_2025_2026_change.R`. v4 maps baseline enrollees' projected income onto the PY2026 OEP distribution (`base_file/R/11_marketplace_adjust.R:55-66`), so the model's current-law income mix is partly fitted to PY2026. Neither the Conductor nor Reviewer2 has read that script's output in this cycle. This test can reject a response that is far too large or too small; it cannot validate the model's current-law level.

**Disclosed before registration (descriptive reads, post hoc, `results/aca_ptc_reconciliation/cms_test/`).** Model current law (base) vs enhanced (scen), CY2026, on-exchange under-65 people: total stock 14.63M vs 21.29M (-31.3%); at or above 400% FPL 1.52M vs 4.03M (-62.3%); share at or above 400% 10.4% vs 18.9%; ages 55-64 share 21.0% vs 22.0%; bronze within 400%+ 69.9% vs 78.6%. Under current law every 400%+ enrollee has zero credit (0.96M split ESI and marketplace, 0.39M singles, 0.17M families). Under enhanced credits 2.49M of the 4.03M receive a credit.

**Model quantity.** Proportional change from the enhanced (scen) to the current-law (base) CY2026 stock, by PUF FPL band and age band, from the existing trace unit file (no new scenario). Report all people and positive-credit people separately.

**Observed quantity.** Proportional change in plan selections from PY2025 to PY2026, CMS state-level OEP files, 50 states plus DC, all platforms, sources and md5 as in `references/MANIFEST.md`. Bands: `FPL_LT100`, `FPL_100_150`, `FPL_150_200`, `FPL_200_250`, `FPL_250_300`, `FPL_300_400`, `FPL_400_500` plus `FPL_GT500`, `FPL_OTHR` reported separately; age bands as published.

**Unknown income.** When credits end, some higher-income enrollees stay enrolled but stop requesting financial assistance and move from a reported band into `FPL_OTHR`. Treat this with worst-case bounds: the observed 400%+ decline ranges from the reported-band decline (upper end, all exits real) to the reported-band decline net of the full increase in `FPL_OTHR`, if any (lower end, all of that increase came from the 400%+ bands). The model analog is the all-people 400%+ change, since model zero-credit enrollees remain in their band.

**Primary endpoints and rule (revised per Reviewer2 ruling 2).** Ratio R = model proportional decline / observed proportional decline.

1. **E1, 400%+ selections.** Under current law every model enrollee at or above 400% has zero credit, and most real counterparts would not apply for assistance and would sit in `FPL_OTHR`. Two pairings, both using the model's all-people 400%+ decline (62.3%): (a) against the observed decline net of the full `FPL_OTHR` increase (lower observed end), the right analog because model current-law 400%+ enrollees are zero-credit non-applicants; (b) against the observed reported-band decline (upper observed end), which corresponds more closely to applicants. **Pairing (a) governs the verdict**; R1 is reported as the full interval across both pairings, and the verdict uses that interval. The model positive-credit decline (2.49M to 0, 100%) is reported as descriptive only.
2. **E2, total selections.** R2 from the model's total decline (31.3%) against the observed total decline.

**65+.** The model is under 65. Bound the change in `Age_GE65` by removing it wholly from the 400%+ bands at one end and wholly from the lower bands at the other, as in the stock test.

**Degenerate cases.** If the observed decline (at the relevant end) is at or below 2%, R is undefined and that end counts as fail high; no ratio is reported.

**Missing cells.** If a used column is `NR` or missing for a state in either year, drop the state from both years, list it, and report the share of selections dropped. If more than 5% of selections are dropped, the endpoint is inconclusive.

**Band: [1, k], k = 3.** Rationale: PROMPT is a permanent equilibrium; PY2026 is the first OEP after expiration. First-year inertia and auto re-enrollment (selections counted though never paid) mute the observed change. CBO's December 5, 2024 letter accompanying the D34 comparator projects expiration raising the uninsured by 2.2M in 2026 against 3.8M a year on average over 2026-2034, a first-year share of about 0.58, so a correct steady-state model implies R near 1.7, with OEP counting adding further muting. Caveats: (a) that share is CBO's uninsured effect at all incomes, not specific to 400%+; (b) inertia may be weaker for unsubsidized 400%+ enrollees who face a full-price bill after auto re-enrollment, which argues for a tighter band at E1; (c) k = 3 is a judgment call. Using CBO's timing to set a tolerance fits no parameter. **Sensitivity:** verdicts at k = 2 are reported, labeled, with no change to the primary rule. Pass: R interval inside [1, k]. Fail high: wholly above k. Fail low: wholly below 1. Otherwise inconclusive.

**Price-vintage bias on E1.** The observed contrast includes the full PY2025-to-PY2026 benchmark increase (about 26%), of which CBO attributes about 4.3 points to expiration. The model holds 2026 prices on both sides. Non-expiration premium growth bites hardest on unsubsidized 400%+ enrollees, which inflates the observed E1 decline and biases R1 down. A fail high is robust to this; a pass is weakened.

**CMS side.** Recomputed from the PUFs in `references/cms_oep_puf/` with md5 checks against `references/MANIFEST.md`, by a script committed before it is run. `choice_model/output/oep_2025_2026_change.csv` is not reused.

**Secondary (descriptive).** Change in each FPL band share and age band share; change in the 400%+ bronze share is not computable from state-level files. Pair OEP totals with early-2026 effectuated state totals as a bound on non-payment, labeled descriptive.

**2026 confounders (verified from primary sources, `d34_working_notes/confounders_verified.md`).**

- *Same direction as expiration, mostly below 400%:* end of the monthly 150% FPL special enrollment period (rule provision not stayed); no credit for enrollment through an income-based SEP (P.L. 119-21 sec. 71304); no credit for lawfully present immigrants below 100% FPL (sec. 71302); DACA recipients excluded (effective August 25, 2025); end of the automatic 60-day extension for income inconsistencies; repayment caps on excess APTC removed from tax year 2026 (sec. 71305), a deterrent mainly at low and uncertain incomes.
- *Same direction at all incomes:* PY2026 benchmarks rose about 26% nationally (KFF; $497 to $625 for age 40), part of which is itself a response to expiration. Unsubsidized 400%+ enrollees face the full increase.
- *Opposite direction or composition only:* bronze and catastrophic plans become HSA-eligible from 2026 (sec. 71307); the CMS catastrophic-plan hardship exemption for people ineligible for APTC on income (September 2025, checked only via the CMS fact sheet) may shift some 400%+ enrollees to catastrophic plans, which stay in the state totals.
- *Not in force for PY2026:* seven of nine challenged integrity-rule provisions were stayed nationwide on August 22, 2025 (City of Columbus v. Kennedy), including the $5 auto re-enrollment charge, pre-enrollment SEP verification and the income-verification provisions; the open-enrollment period was unchanged (November 1 to January 15 on HealthCare.gov); lawful-presence restrictions start in 2027 and pre-enrollment verification in 2028. No extension of the enhanced credits was enacted.
- *Platform shifts* (Illinois to a state-based marketplace for PY2026, unconfirmed) do not matter because all platforms are summed.

Because the policy confounders that took effect fall mainly below 400%, E1 is less exposed to them than E2, but E1 carries the price-vintage bias above; E2 is confounded toward a larger observed decline, which biases R2 down.

**Outputs.** `results/aca_ptc_reconciliation/expiration_contrast/`; script `choice_model/analysis/expiration_contrast.R` (Programmer); results memo in `docs/research/results/`.

**Addendum, 2026-12-07 (before any CMS PY2025 or PY2026 value was read).** Resolves a contradiction in the E1 definition, which said both that pairing (a) governs the verdict and that the verdict uses the interval across both pairings. Ruling, per Reviewer2: **the E1 verdict uses the full R1 interval across pairings (a) and (b)**; pairing (a) is reported as the preferred point estimate.
