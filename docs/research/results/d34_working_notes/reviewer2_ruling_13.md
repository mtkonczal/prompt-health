# Reviewer2 ruling 13: PY2026 current-law 400%+ level check (rival c)

2026-12-07. Read `base_file/R/11_marketplace_adjust.R`, `base_file/run_marketplace_adjust.R`, `base_file/output/marketplace_adjustment_{summary,income,age_group}.csv`, `choice_model/R/03_singles_data.R` (observed forcing), `choice_model/analysis/expiration_contrast.R`, the three CSVs named in the request, and the 2026 state-level OEP PUF the base file reads (summed in Python, read-only; no R). Figures marked [R2] are my arithmetic, post hoc.

## 1. Is the check meaningful? No. Ruling 12's rule is withdrawn.
- **What is fitted (Step B).** Within each state group (10 non-expansion states, the rest), v4 maps each lawful under-65 enrollee tax unit's annual-FPL rank onto the PY2026 OEP cumulative distribution by income band. Denominator: all selections reporting a band plus `FPL_OTHR`, all ages (65+ included), 51 states. `FPL_OTHR` is placed wholly above 400%, split 400-500 vs >500 pro rata. Above 500%, projected = max(annual, 500).
- **What is not fitted.** The total level (CBO February 2026, 16.89M x 0.982 under-65 share = 16.59M, not CMS), and the state-group weights (Step A targets them with unit weight; realized exp 51.9% vs CMS 46.1% under 65).
- **Result [R2].** v4 400%+ share by group: exp 15.76% vs CMS 15.78%; non-exp 3.76% vs 3.77%. Exact. Pooled v4 share 10.0% (1.66M of 16.60M) equals CMS group shares at model group weights (10.0%); at CMS weights it is 9.3%. The choice model's base reproduces observed v4 choices (exact shifter calibration), so the current-law 1.52M of 14.63M (10.4%) is fitted share times CBO level, not a prediction. I did not trace the 2.0M gap from v4's 16.60M to 14.63M (ratio 0.92 at 400%+, 0.88 overall).
- **The ruling 12 rule was decided by construction.** The count exceeds 1.07M because v4 puts all unknown income above 400%. Had v4 spread `FPL_OTHR` pro rata, the share would be 4.85% and the count about 0.71M: "ambiguous" [R2]. My error: the E1 decisions file already said this comparator "cannot validate the model's current-law level", and I did not read Step B before proposing the rule.

## 2. Right comparison
Share, projected FPL, under 65, with `FPL_OTHR` bounds, is the only same-concept pairing, and it is a calibration check, not a test. Counts mix in the CBO level choice, which is common to every band and is a separate, disclosed decision (`level = "cms"` exists as a sensitivity). Annual FPL (2.89M on-exchange) has no OEP analog. The ACS form of (c) (annual income, on- plus off-exchange; model off-exchange 400%+ base 1.80M) cannot be reached with OEP at all.

## 3. What it shows [R2]
- Full 51-state file: reported 400%+ 1.068M (401,775 + 665,838), `FPL_OTHR` 1.079M, 65+ 0.414M, under-65 22.717M. The request's 1.065M and 0.878M are E1's 47-state figures (DC, MN, NY, RI dropped, 1.8% of selections); its 8.4% divides a 47-state numerator by the 51-state total. Use 51 states here, since v4 does.
- Under-65 400%+ share bounds: 2.9% (all 65+ at 400%+, no `FPL_OTHR`) to 9.45% (all `FPL_OTHR`, no 65+). Model 10.4% sits at or just above the top, by construction plus group weights. On composition the base cannot be "too low"; that is a property of the fit, not evidence.
- Level only: model 14.63M vs February 2026 effectuated 19.17M x 0.982 = 18.83M under 65 (ratio 0.78). Paid-selection ratio 19.17 / 23.13 = 0.83. A level shortfall, if real, is all bands, not 400%+.

## 4. Wording
- **Results note:** see the handback (under 120 words).
- **Tracker:** see the handback; replaces next-test item (1).

## 5. Post hoc labels
Label the whole check descriptive and post hoc. The rule was set with the model numbers and the mapping both disclosed, and its outcome was fixed by v4's `FPL_OTHR` allocation. No D28 registration exists or is needed (no scenario run, no verdict). Do not record "rejects (c)". Next: queue item 2, below-400% credit per enrollee ($3.31B).
