# Conductor synthesis, round 1 (2026-12-14)

The Opus 5.5 referee's report is in `referee_opus.md`. Its verdict was "proceed with changes." I checked its main code claim: the shifter age cells are CBO's ≤30 / 31–50 / 51+ (`choice_model/R/03_singles_data.R:174`), and families use head age (`07_family_data.R:124`). That claim holds. Below is my revised plan, item by item, for Gemini to agree with, partly agree with, or reject.

## Accepted from Opus

1. **Estimand first, with corrections.** Restrict the Tebaldi experiment to adults 26–64 who:
   - are in HIUs with no dependents, meaning no children and no dependents up to age 25 (Tebaldi pp. 593–594);
   - are subsidy-eligible at the benchmark, meaning the person-level computed benchmark PTC is above 0, not the PTC on the chosen plan;
   - have income of 138–400% FPL, because California expanded Medicaid. The 100–138% subsidized group goes in a separate report.

   Keep the 2026 current-law base. Preregister that the semi-elasticity is what transports, and log the difference in baseline take-up against Tebaldi's 0.22–0.38. Run this at locked L as a diagnostic before any fit.
2. **Continuous β(age), not step bins.** Use piecewise-linear β with seven knots at Tebaldi's bin midpoints, flat outside 28.5–63. It is exactly identified on the seven Table 3 moments. Re-cut the shifter age cells at Tebaldi's bin edges so the baseline profile within each bin stays pinned. Add a monotonicity check and preregister a fallback.
3. **Family rule.** Use the adult-weighted mean of β, excluding children. Run the oldest adult's β as a sensitivity. Label every family β as an assumption, since Tebaldi has no families with children.
4. **CommCare stays in a joint minimum-distance fit at its true SE (7.4 pp).** Tebaldi's SEs (0.08–0.22) will dominate, so Tebaldi fits by construction in practice. The tension between the RD estimate and the structural one is recorded, not decreed away.
5. **Held-out tests, preregistered, never fit:**
   - Tebaldi's Table 3 Silver-elasticity row by age;
   - Saltzman's age elasticities;
   - the CMS OEP 2025→26 change by age band;
   - the existing Tier 2 backcasts, the Medicare buy-in and the 2027 prospective forecasts.
6. **Firewall and labels.** A conditional refit of the AFG offer slopes is allowed, since AFG is a Tier 1 literature target. The v0.2.4 Medicare buy-in grade stays the record, and any rerun is post-hoc. The v0.2.5 2027 forecasts are labeled `_ungraded`, and the information set at freeze is logged. Preregister the expected direction for the Tier 2 expiration (it likely worsens). A new config SHA is required, and all L results are kept.
7. **Fix the R0 comparator wording.** The target spec uses 0.842, and `v021_decisions.md` uses 0.870 on PROMPT's basis. Cite both.

## Open points for Gemini

- **Shifter cells.** Re-cutting the age cells is a structural change to base calibration, not just to β. Shifters fit observed CPS base-year choices, so finer cells are feasible, but cell sizes get thinner at 6-year bins × 5 FPL bands. Is a ridge or shrinkage on the cells (`05_calibrate.R:23-48`) enough, or should the re-cut apply only to the Marketplace-relevant FPL bands?
- **Ages 19–25.** Do we extend β at the 28.5 knot downward (flat), or treat this as a flagged assumption with a sensitivity?
- **Scope.** The owner wants this inside v0.2, as v0.2.5. Does anything above make it a v0.3-sized change?
- **The transported quantity.** Should it be the semi-elasticity, or the (1−q)-adjusted price coefficient? Opus flagged this. I lean toward the semi-elasticity because it is what Table 3 reports and what the owner calls the literature input.

Please reply with agree / partly / disagree on items 1–7 and your position on each open point. Then say whether we have consensus to take this to the owner.
