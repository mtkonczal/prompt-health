# Enhanced credit extension score: decisions (D28, D74, D85)

Registered December 12, 2026 for roadmap Step 5. No extension run on the v0.2 code has been seen. Companion: `eptc_extension_score_expectations.md`.

## Calibrations

- **L:** `choice_model/config/v02_literature.R`, SHA-256 `88c95418fc8a4ec4e2fa5999baaa5ccd718b096d35a2c4ab70893e6491c87935`, β 58.0942 (D89), θ 0.025, on the D87 code with `fam_obs_tie2` and `fam_pub_dominance` on.
- **A:** L with the shared 2021 β solved so Backcast 1 gives −18.0% (D85; `calibration_a_decisions.md`). β per `v02_anchored_2026.R` once locked. If A has no solution under its stop rule, **all extension runs are HELD** pending an owner ruling; L is not run alone as a substitute headline.
- **Headline: A** (D85). The extension reverses the 2026 shock A is anchored to. L is reported as the high end of the coverage effect.

## Scenarios

Reference: 2026 base (`asec2026_persons_v6_areas.rds`), current-law 2026 schedule (`applicable_pct_schedules()$current_law_2026`, 9.96% cap, 400% FPL cliff), premiums re-solved, employer offers on.

| Arm | Schedule | Offer response | Comparator |
|---|---|---|---|
| P (headline) | `$enhanced` permanent (0% to 8.5%, no 400% cap) | permanent | CBO 61734, 60437; Urban Sep 2025 |
| T | `$enhanced` through 2028 | offers frozen at reference; permanent response beside it as a bracket | CBO S. 3385 (2028) |

- **Steady state:** CY2026 static on the 2026 base, both arms. This is the coverage score.
- **Cost path:** `run_projection.R aligned 2026:2035` with the ledger (D78 decision 3: statutory drift with CBO alignment), FY via `ledger_fiscal()`. P scores FY2026–35 and FY2028–35; T scores FY2026–35.
- **Arm T offer rule.** No temporary κ is created (roadmap: no change to κ). T runs with employer offers frozen at the reference, and the same schedule with the permanent offer response is reported beside it. The two bound the offer response; CBO's −2.1M ESI should lie between them.
- **D88 sensitivity (required):** arm P with ungated families' predicted Medicaid/CHIP for eligible members held at base (see Module behavior).

## Envelope (verified from repo files)

| Source | Item | Value | Location |
|---|---|---|---|
| CBO 61734 (Sep 18, 2025) | deficit FY2026–35; insured | $349.8B; +3.6M (2030), +3.8M (2035) | `references/text_extracts/2025-09_61734_selected_health_coverage_policies.txt` lines 110–114 |
| CBO 61734 | insured plateau CY2028–35 | +3.66M (derived, 29.3/8) | `references/reading_notes/2025-09_61734_selected_health_coverage_policies.md` (b) |
| CBO 61734 | deficit FY2028–35 | $294.5B (derived from Table 1) | same; `docs/research/results/cbo_comparison_results.md` |
| CBO 61734 | benchmark | −7.6% average 2026–35 | extract line 116 |
| CBO 60437 (Jun 24, 2024) | insured; ESI; Medicaid/CHIP; Marketplace | +3.4M; −3.5M; +0.5M; +6.9M (avg 2025–34) | `2024-06_60437_..._letter.txt` lines 172–193 |
| CBO 60437 Table 3 | entrants at or above 400% FPL | 3.5M of 6.9M (50%; 51% as rounded in `vintage60437_decisions.md`) | same, line 408 onward |
| CBO 60437 Table 3, derived | credit per 400%+ entrant | $113.1B over 34.66M entrant-years = $3,263 nominal; **$2,692** at premium index 1.212 | `docs/research/preregistrations/vintage60437_decisions.md` line 28 (index from `aca_ptc_comparison.R`) |
| CBO 60437 | BHP and 1332 spending | +$17B of $335B | same, lines 143–144 |
| CBO S. 3385 (Dec 10, 2025) | 2028 insured; Marketplace; ESI; Medicaid; benchmark | +4.0M; +6.2M; −2.1M; +0.4M; −9.0% | `2025-12_s3385_..._2028.txt` lines 44–61 |
| Urban, Buettgens et al. (Sep 2025), Table 2 | 2026 uninsured; ESI | −4.765M; −3.221M | `references/external/other_models/urban/2025-09_Urban_Buettgens_etal_4.8M_lose_coverage_ePTC.pdf` |

RAND has no published estimate of this policy (`references/other_model_estimates.md` section 3).

## What is graded (both calibrations, A headline)

1. **Insured gain, steady state, arm P:** inside +3.2M to +5.0M (memo Part I §3, spanning CBO's plateau and Urban).
2. **Deficit FY2026–35, arm P:** within ±15% of $349.8B ($297.3B to $402.3B). FY2028–35 against $294.5B reported beside it (no 2026 ramp in the model).
3. **Share of new Marketplace enrollees at or above 400% FPL, arm P:** at least 40% (CBO 50%).
4. **Credit per entrant at or above 400% FPL, arm P:** within ±25% of $2,692 ($2,019 to $3,365), the value registered in `vintage60437_decisions.md` (2026 premium level; an undeflated 2025–34 average would be about $3,263). Model credits in 2026 dollars on the same entrant definition.
5. **Arm T, 2028:** insured within ±10% of +4.0M and benchmark within ±1.5 pp of −9.0% (the bands used in `cbo_comparison_decisions.md`), graded on the frozen-offer run; the permanent-offer run is the bracket's other end, reported.

Reported, not graded: ESI, Marketplace, Medicaid/CHIP, off-exchange, benchmark (P), BHP/1332 line, the D88 sensitivity.

**Rules.** No parameter, shifter rule or tolerance moves after any run is seen. A miss gets a mechanistic explanation in the results memo, old (v0.1.10) and new side by side. Non-convergence voids the cell.

## Module behavior the score assumes (Step 6, default off, own tests)

- The enhanced schedule and the permanent offer response run under the 2021 log utility with `offer_kappa_size`. A frozen-offer option (offers held at the reference state) for arm T, with a test that it reproduces the reference offers exactly.
- `run_projection.R` runs the v0.2 config end to end with the ledger and the D87 gate in every projected year (fixed per the D86 Addendum).
- **D88 sensitivity switch:** a reporting-level override. In families whose observed alternative does not trigger the D87 gate, Medicaid/CHIP-eligible members (as D88 counts them; children carry 99% of the mass) keep their base coverage distribution; other members' choices change as in arm P. Needs a conservation test (those members' persons sum to base) and a test that gated families are untouched. Cost lines use the overridden coverage.

## December 12 addendum: D88 sensitivity, held and carried lines (Step 6 flags 3 and 5)

Written December 12 while the first run of `test_d88_hold.R` was in progress, before any of its output was seen. That test scores arm P on the default preset, not on L or A. No L or A extension run had been made. The addendum states no measured number. It narrows "Cost lines use the overridden coverage" above; nothing else changes.

- **Held members.** Members flagged `medicaid_chip_elig_hisim` in both the base and the scenario, in families the D87 gate does not reach (no still-eligible child observed enrolled; `fm_pub_dominance()`). Each keeps their base distribution over uninsured, Medicaid/CHIP, ESI, Marketplace and off-exchange, plus the dual ESI and Medicaid memo. Other members of the same family keep their arm P choice. Choices are not re-solved.
- **Held lines.** Family and total coverage, every band, unit set and convention. The person-priced Medicaid/CHIP federal line, priced as in the arm P ledger.
- **Carried from arm P, labeled.** PTC outlays, revenue reductions and gross; the ESI exclusion offset; any BHP/1332 line. These are priced per family alternative, and a member-level hold has no family alternative to price. Net federal cost is the arm P net with the Medicaid/CHIP change replaced by the held one.
- **Reported beside it.** Held members' ESI and Marketplace mass moved by the hold, the size of what the carried lines miss. Code: `choice_model/R/30_d88_hold.R`; test: `choice_model/tests/test_d88_hold.R`.
- **December 12, after the test runs (a miss).** On the default preset (not L or A), the hold moved held members' ESI by +0.156M and Marketplace by 0.000M; Medicaid/CHIP moved −0.169M. The expectations file says Marketplace and ESI change by under 0.03M. The ESI shift misses that expectation by about five times. Nothing was retuned. The carried ESI line does not reflect this shift, so the sensitivity's net cost is labeled partial and the person-level ESI and Marketplace gaps are reported beside it.
