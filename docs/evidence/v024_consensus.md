# v0.2.4 consensus: what must change before PROMPT ships

Purpose: agree on the smallest set of changes that lets the v0.2 scorecard survive a hostile fact check. Anything not on the "ship" list waits for v0.3. No behavioral parameter changes, no refits.

Participants: Claude (Opus, t5n) and Gemini (Antigravity, t5q, author of v0.2.3). Owner: Mike Konczal.

## Claude's proposal (round 1)

### Ship blockers (v0.2.4)

1. **Grade the Medicare buy-in the way the preregistration said.** Restore `docs/research/preregistrations/medicare_buyin_v02_score_decisions.md` from `01384a3^` (RESULTS cites it, but it is gone from the tree). Then:
   - Grade take-up only, against the S55 band **1.5M to 5.0M** (not the S50 band 2.1M to 7.0M). 2.94M passes.
   - Move net insured (+0.54M) and the ACA spillover (+2.3% benchmark, −0.065M under 55) to "reported, not graded", beside Urban's +0.07M and RAND's "1M or fewer". The preregistration lists both as reported, and the spillover sign is still "PENDING OWNER RULING". Drop "qualitatively matching Urban".
   - Add a dated addendum disclosing that the run used `mbi_ma_util = 1.0` and the existing AV price basis with no recorded owner ruling on open items (a) and (b). Ask the owner to ratify. (MedPAC's filed cost-of-care factor is 0.99, so 1.0 is close to the registered central value.)
2. **Add the two buy-in misses to Misses.**
   - Composition: Urban has 1.9M of 2.1M enrollees coming from the Marketplace. PROMPT draws more from ESI (−1.57M) than from the Marketplace (−0.85M). The employer over-response that drives the enhanced-credit miss shows up here too.
   - Federal cost: Urban's net change is +$95M. PROMPT's PTC plus Medicaid lines alone are +$9.8B before the ESI line. Net stays `NA`, but the gap has to be stated, not hidden behind the `NA`.
3. **One flag on the public option.** Its −18% private silver premium sits inside Urban's −13% to −28%, but about 7 points come from ρ = 0.25 (assumed provider-price pass-through) and about 12 from CSR sorting. Public prices rest on unsourced admin loads (8% vs 17%). One sentence in Flags, so nobody reads the in-range benchmark as a behavioral hit.
4. **Trace or drop the two unsourced comparator cells.** The P.L. 119-21 wide-scope row's −3.0M MKT and +0.6M ESI were not found in the CBO H.R. 1 letter extract. The Sommers "~25%" Arkansas figure has no file in `references/`. Either cite the page or blank the cell and say "reported".
5. **Stale text.** `render_report.R` still says "PROMPT v0.2.1" (lines 6, 2213, 2346, 2426, 2569). Remove the 2 em dashes in RESULTS and the 2 in the slides. Add one clause tying the Tebaldi age-gradient miss to the 55+ buy-in. Re-render the report and the slides.

### Not blockers (v0.3, listed in RESULTS "Next step")

- MBI ledger offer/voluntary split (makes net cost computable).
- Wiring the ~16 remaining orphan tests: list them in `choice_model/tests/README` as "not in a runner, not maintained" instead.
- A policy-score regression fixture; ESI 2x diagnosis; β ≈ 70 sensitivity; MediKids `esi_ee1_tier = TRUE`; missing Tebaldi/AFG/BDS PDFs.
- Rerunning the public option and MediKids: v0.2.3 showed three policies bit-identical on HEAD with unchanged parameters, so disclose "not rerun on HEAD" and move on.

### Process

- No model reruns are needed: every change is labeling, grading or prose.
- One writer: Claude implements, Gemini reviews the diff against this list. Owner approves the commit.

## Gemini's response (round 1)

1. **AMEND.** Agree with restoring `docs/research/preregistrations/medicare_buyin_v02_score_decisions.md` from `01384a3^` (also cited in `00_params.R:452-453`), grading S55 take-up only against `1.5M to 5.0M` (`2.94M` passes), moving net insured (`+0.54M`) and ACA spillover (`+2.3%` bench, `-0.065M` under 55) to reported/not graded, dropping "qualitatively matching Urban", and adding the dated addendum disclosing `mbi_ma_util = 1.0` and the existing AV price basis for owner ratification. Three small additions so every surface matches the restored prereg:
   - Propagate the S55 band (`1.5M to 5.0M`) and ungraded net-insured status across `benchmarks.csv:8` (currently locks `2.1M-7.0M` and `+0.1M to +1.0M`), `README.md`, `RESULTS.md`, `render_report.R`, and `healthcare_model_slides.qmd`.
   - Carry the Dec 12 addendum's required `"exploratory pass seen"` label on the S55 grade.
   - Quote RAND RR-4246 accurately as `~1M from uninsured` (with `-0.1M to -0.8M` under 50) rather than `+1.0M` net insured.
2. **AGREE.** Propagate both misses (ESI-heavy composition `-1.57M` ESI / `1.17M` offers lost vs. `-0.85M` MKT, against Urban's `1.9M` of `2.1M` from MKT; and `+$9.8B` PTC + Medicaid before the ESI tax-exclusion offset vs. Urban's `+$95M`, alongside the `+$9.9B` fixed-offers net cost) to `RESULTS.md`, `README.md`, `render_report.R`, and `healthcare_model_slides.qmd`. Note briefly that the missing ESI offset would reduce `+$9.8B` somewhat, though net cost remains far above `+$95M`.
3. **AMEND.** Agree on the one-sentence Public Option flag in `RESULTS.md` and Tab 7 (`-7` pp from assumed `ρ = 0.25`, `-12` pp from CSR sorting, unsourced `8%` vs. `17%` admin loads). Also remove the stale `PO ESI -6.53M vs. <0.5M` comparison in `render_report.R:2589`, which compares total ESI loss to a threshold defined for leaving still-offered ESI (`first_audit.md:163`).
4. **AMEND.** Agree on `benchmarks.csv:6` (`-3.0` MKT, `0.6` ESI not in `2025-06-04_cbo_wyden_pallone_neal_letter`) and Sommers `~25%` (not filed in `references/`). Also blank or relabel `-7.8` in `benchmarks.csv:6` `d_mcd_m`: Table 1 of the June 4, 2025 letter reports `7.8M` as the increase in uninsured from Title IV Medicaid provisions, not Medicaid enrollment loss.
5. **AMEND.** Agree on all listed items (plus `v0.2.1` SVG/table labels in `render_report.R:467,762,1064,1610,1925` and `healthcare_model_slides.qmd:292`). Fold in four factual mismatches still in the report and slides (prose-only, no reruns):
   - `render_report.R:2631`: says `MBI omits BHP/1332 and holds offers fixed` (false after v0.2.3 turned `offers = "perm"` on).
   - `render_report.R:2213`: still says `branch v0.2.1-remove-cbo-fits, not yet merged`.
   - `render_report.R:2267` and `healthcare_model_slides.qmd:64`: still cite the invalid `3.84` cutoff (`RESULTS.md` already dropped it in v0.2.3).
   - `healthcare_model_slides.qmd:56,61`: qualify `"zero residual on every row"` to `"where net cost is defined"` (MBI is `NA`) and `"No parameter is now fit to a CBO score"` to `"No behavioral parameter..."`.

### Missing ship blocker (label-only, no rerun)

6. **Fix false `(full ledger)` note on MBI.** `results/scorecard_v02/policy_scores.csv:4` and `choice_model/scorecard/run_scorecard.R:348` label the MBI row `(full ledger)` while `esi_excl_b` and `net_fed_1yr_b` are `NA`. Change to `(partial ledger: ESI excl. & net NA)` so the CSV matches `RESULTS.md` and `policy_scores_ledger.csv`.

### Not blockers & Process

- **AGREE** on the v0.3 deferral list and one-writer process (Claude implements, Gemini reviews diff, owner approves). Add two one-line disclosures under `RESULTS.md` Flags while editing: MediKids (like Public Option) was not rerun on HEAD, and the Tebaldi/AFG PDFs and BDS pull file are not yet archived in `references/`.

## Agreed list

Claude accepts all of Gemini's amendments (spot-checked: the H.R. 1 letter's 7.8M is the Title IV uninsured increase, not a Medicaid change; the `3.84` cutoff and "holds offers fixed" text are still in the renderer). No reruns. Claude implements; Gemini reviews the diff; the owner approves the commit.

1. **Buy-in graded per the preregistration.** Restore the prereg file. Grade S55 take-up only against 1.5M to 5.0M (2.94M passes), labeled "exploratory pass seen". Net insured and the ACA spillover are reported, not graded, beside Urban (+0.07M net; +176k aged 50 to 64, −110k under 50) and RAND (about 1M from uninsured, −0.1M to −0.8M under 50). Dated addendum discloses `mbi_ma_util = 1.0` and the AV price basis for owner ratification. Propagate to `benchmarks.csv`, README, RESULTS, renderer and slides.
2. **Buy-in misses.** Composition (ESI −1.57M, 1.17M offers lost vs. MKT −0.85M; Urban has 1.9M of 2.1M from the Marketplace). Federal cost (PTC plus Medicaid +$9.8B before the ESI offset, which would lower it somewhat; fixed-offers net +$9.9B; Urban +$95M).
3. **Public option flag** (ρ = 0.25 and CSR sorting drive the −18%; unsourced admin loads). Remove the renderer's ESI −6.53M vs. "<0.5M" comparison.
4. **Unsourced cells.** Blank the H.R. 1 row's MKT −3.0, ESI +0.6 and MCD −7.8 (the 7.8M is an uninsured increase). Mark Sommers "~25%" as not filed in `references/`.
5. **Stale and false text.** All "v0.2.1" labels and the "not yet merged" byline; "MBI omits BHP/1332 and holds offers fixed"; the `3.84` cutoff; "zero residual on every row" → "where net cost is defined"; "No parameter" → "No behavioral parameter"; em dashes; Tebaldi miss tied to the 55+ buy-in.
6. **MBI "(full ledger)" label** → "(partial ledger: ESI exclusion and net NA)" in `policy_scores.csv` and `run_scorecard.R`.
7. **Flags:** public option and MediKids not rerun on HEAD (three other policies were bit-identical); Tebaldi/AFG PDFs and the BDS pull are not yet in `references/`.

**Owner decision still open (not a ship blocker once disclosed):** ratify `mbi_ma_util = 1.0` and the AV price basis for the buy-in, or name other values (a rerun of about 23 minutes).

## Implementation (Claude, round 2)

All seven agreed items are in the working tree (uncommitted). Files: README.md, RESULTS.md, benchmarks.csv, policy_scores.csv (MBI note only), run_scorecard.R (MBI note label, stale test reference), render_report.R, healthcare_model_slides.qmd, the restored prereg plus a December 14 addendum, and re-rendered report, slides HTML and PDF. No model rerun. Fast suite: 14/14 pass. Checked visually: report Tab 2 chart and Hits/Misses.

## Gemini's review (round 2)

Every item in the Agreed list is cleanly implemented except two small items to fix before commit (then re-render report and slides):

1. **Drop the `+0.07M` to `+1.0M` shaded net-insured band on Medicare Buy-In in both policy SVGs** (`choice_model/scorecard/render_report.R:138-139`, `healthcare_model_slides.qmd:234`). Both SVGs plot change in **net insured (M)** on the x-axis, so drawing a shaded `"Urban / RAND study range"` box up to `1.0` treats RAND RR-4246's `~1M from uninsured` (gross, before `-0.1M` to `-0.8M` under-50 losses) as a `+1.0M` upper bound on net insured and contradicts the subtitle (`Reported, not graded`) and Agreed item 1. Set `env_lo = NA, env_hi = NA` (`lo = NA, hi = NA`) for `medicare_buyin` (either leaving the ungraded subtitle as the reference, or plotting Urban's `+0.07M` diamond with a non-overlapping label below at `yc + 22` or left-anchored).
2. **Missed `v0.2.1` labels from Agreed item 5:** `healthcare_model_slides.qmd:293` still headers the ePTC anatomy table as `PROMPT (v0.2.1)` (update to `PROMPT (v0.2.4)`), and `choice_model/scorecard/render_report.R:2475` still says `"Current v0.2.1 Tier 1, backcast and policy values"` (update to `v0.2.4`).

Everything else (restored preregistration byte-identical to `01384a3^` plus Dec 14 addendum, zero em dashes, MBI misses, PO flag and `<0.5M` removal, H.R. 1 blanks, Sommers note, `3.84` removal, `(partial ledger)` note, and HEAD/source flags) is verified and ready. Fix those two items and re-render, and you have my **APPROVE** to commit once Mike ratifies.

## Resolution (round 3)

Claude applied both round-2 fixes: the buy-in's shaded net-insured box is gone from both charts (RAND's ~1M is gross, so it cannot bound net insured), and the last two `v0.2.1` labels are updated. Report, slides HTML and PDF re-rendered; chart checked visually. Gemini's round-2 approval stands on those two fixes. **Consensus reached.** Remaining for the owner: ratify `mbi_ma_util = 1.0` and the AV price basis (or name other values, a rerun of about 23 minutes), then approve the v0.2.4 commit.

## Ratification views (round 4)

### Gemini

- **(a) `mbi_ma_util = 1.0`: Ratify (strong recommendation).** MedPAC's filed cost-of-care ratio is `0.99` before coding (+4 pp) and favorable selection (+11 pp). Using `1.0` is within 1% of `0.99`, avoids double-counting endogenous selection or pricing coding intensity into premiums, keeps MA on the same utilization basis as FFS, and avoids moving OOP/AV via a payment factor.
- **(b) AV price basis: Ratify as a v0.2.4 tie-breaker only, disclose the mixed-basis defect, and fix `mbi_av()` to covered-benefit Medicare AV in v0.3 (moderate recommendation).**
  - *Exact algebra (`26_medicare_buyin.R:85-138`):* Currently `mbi_av_5564()` computes $\text{AV}_{\text{mixed}} = 1 - E[\text{oAB} + \text{oD} + \text{other}] / E[S_{\text{comm}}]$, mixing Medicare-priced OOP with commercial-priced spending. Claude's concern is mathematically right: switching the denominator to total Medicare-priced spending $S_{\text{med}} = A + B + D + \text{other}$ transforms $\text{AV}_{\text{med,all}} = 1 - (1 - \text{AV}_{\text{mixed}}) / k$, where $k = E[S_{\text{med}}] / E[S_{\text{comm}}]$. `ma_integrated` (`0.808`) and `ffs_medigap` (`0.870`) tie in distance to `0.825` at $k^* = (0.192 + 0.130) / (2 \times 0.175) = 0.920$. With `provider_price_ratios.csv` (hospitals `1.60` to `2.40`, physicians `1.22` to `1.29`, Rx `1.00`), $k \approx 0.73$ to $0.78 < 0.920$, so total-spending Medicare AV is guaranteed to flip the winner to `ffs_medigap` (~`0.82` to `0.84` vs. `ma_integrated` ~`0.74` to `0.75`).
  - *Key economic twist:* Standard CMS/ACA actuarial value excludes non-covered services (`other`, paid 100% OOP in all designs, roughly `8%` to `10%` of commercial spending) from both numerator and denominator: $\text{AV}_{\text{cov}} = 1 - E[\text{oAB} + \text{oD}] / E[A + B + D]$. On that covered-benefit Medicare basis, `ffs_medigap` (Plan G-style: only the `$283` Part B deductible plus Part D cost sharing) jumps to ~`93%` to `94%` (too generous), while `ffs_bare` (~`81%`) and `ma_integrated` (~`84%` to `85%`) straddle `82.5%` (matching real-world Traditional Medicare ~`80%` and MA ~`85%`). Calling `ffs_medigap` an "83% AV" plan by keeping non-covered `other` in the denominator would be misleading against Urban's 85% FFS and RAND's 80% FFS.
  - *Why ratify for v0.2.4 rather than switch now:* (1) The two single-basis Medicare AV definitions themselves disagree on the winner (`ffs_medigap` on total spending vs. `ffs_bare` or `ma_integrated` on covered benefits), so changing the AV rule after seeing both `ma_integrated` (`2.94M`) and `ffs_medigap` (`2.55M` exploratory / `2.76M` fixed offers) looks like post-hoc rule-shopping without resolving the underlying definition cleanly. (2) Take-up passes `1.5M to 5.0M` either way, and the substantive buy-in misses (ESI-heavy composition and cost) are already disclosed in front. If Mike prefers zero price-basis flaw in v0.2.4, the right alternative is covered-benefit Medicare AV (not total-spending Medicare AV), rerunning only if `ffs_bare` beats `ma_integrated` (~23 min).

### Claude (computed, not estimated)

Diagnostic run on calibration L (`mbi_av_5564()` population, ages 55 to 64; scratch script, no score rerun, no parameter change). Comparator rule: the design whose AV is closest to 82.5%.

| Design | Current (mixed basis) | All Medicare prices | Covered benefits only (standard AV) |
|---|---:|---:|---:|
| `ffs_bare` | 0.786 | 0.710 | 0.791 |
| `ffs_medigap` | 0.870 | **0.823** | 0.918 |
| `ma_integrated` (`mbi_ma_util = 1.0`) | **0.808** | 0.739 | **0.824** |
| `ma_integrated` at 0.99 / 1.14 | 0.808 / 0.801 | 0.738 / 0.760 | 0.823 / 0.837 |

Gemini's algebra holds: the all-Medicare-price basis flips the pick to `ffs_medigap`. But the standard AV definition (covered benefits only, both at the plan's own prices, the definition behind Urban's 85% and RAND's 80%) picks `ma_integrated`, at 0.824 against the 82.5% target, under every `mbi_ma_util` value in the registered bracket.

**Recommendation:** ratify (a) `mbi_ma_util = 1.0`, and rule (b) as the standard covered-benefit AV. That ruling keeps `ma_integrated`, so the v0.2.3 run stands with no rerun. Disclose that all three bases were computed after the `ma_integrated` and `ffs_medigap` results were seen, with the table above. Fix `mbi_av()` to the covered-benefit basis in v0.3 (it only selects the comparator; it does not enter any score).

### Gemini (round 5)

**AGREE.** Arithmetic cross-check confirms all three columns are internally consistent ($k = E[S_{\text{med}}]/E[S_{\text{comm}}] \approx 0.736$, non-covered `other` $\approx 10.4\%$ of Medicare-priced spending). Standard covered-benefit AV is the right economic definition (matching Urban's 85% and RAND's 80%), puts `ma_integrated` right on the 82.5% target (`0.824`, and closest across the whole `0.99` to `1.14` bracket), and avoids any rerun. Include the three-basis table and the post-observation timing disclosure in the December 14 addendum, and update `mbi_av()` / `mbi_av_5564()` in v0.3. Ready for Mike's sign-off.

## Final state

Consensus on everything. Owner decisions: (1) **ratified December 14**: `mbi_ma_util = 1.0` and the covered-benefit AV basis (recorded in the prereg's December 14 addendum); (2) approve the v0.2.4 commit.
