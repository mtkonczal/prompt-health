# CBO comparison of the full-extension arm (finish line item 3): decisions (D28)

December 8, 2026. PROMPT v0.1.10 (`d72`). Owner direction 2026-12-08: "Yes, start item 3." Registered before the run, with `docs/research/preregistrations/cbo_comparison_expectations.md`. Revised before the run after adversarial review (item 5 comparator and windows, already-seen list, a duplicate-row guard in the script).

## What is new

The 61734 path test (`vintage61734_path_results.md`) scored insured, benchmark, a gross credit level **inferred** from the deficit (fail, 1.36 high) and growth. With the path ledger (`a11c6dd`), the model now produces **net federal cost**, which compares directly with the deficits CBO prints, with no inferred gross. This row adds that comparison for the permanent extension (61734) and adds the temporary extension through 2028 (S.3385, December 2025), on windows that avoid each estimate's enactment ramp.

## Run (one)

`run_projection.R aligned 2026:2035 baseline,perm_offers,s3385_offers v_item3 --preset=d72 --ledger`. Defaults otherwise: 2026 inputs, alignment to CBO's February 2026 projections (62539), statutory schedules. `perm_offers` = permanent ARPA/IRA with `offer_kappa` (the grid's high arm). `s3385_offers` = the same schedule in 2026-2028 only, with `offer_kappa_temp`; from 2029 there is no policy in the model (no persistence). Nothing refit; no knobs.

## Fitted, held out, already seen

- `beta` and `offer_kappa` are fit to 60437's static insured (+3.4M) and employer (-3.5M); `offer_kappa_temp` is fit to S.3385's employer -2.1M in 2028. **S.3385 employer is not a test.**
- Held out: every dollar figure here, S.3385's insured, marketplace, Medicaid, outside-marketplace nongroup and benchmark in 2028.
- Already seen:
  - the 61734 path run without the ledger (gross $496B CY2028-35, insured, benchmark);
  - the grid path with the ledger, whose high arm is `perm_offers` through 2034 (net 2026-34 $427B). Item 1 is about seven-eighths computable from it (FY2028-35 roughly 0.25 x 39.2 + 347.0 + 0.75 x CY2035, about $405B), so item 1 is not fitted but it is not blind;
  - static temporary-arm numbers (insured +3.89M at `d72`);
  - the S.3385 path through 2028 at `s14` (`p1_refresh_report.md`): 2028 insured +4.09M, marketplace +5.50M, benchmark -8.81%, employer -1.76M, gross $43.8B.
  - New: the S.3385 path at `d72`, and every net figure against CBO's deficits.
- Weak test: S.3385 insured is largely implied by the `beta`/`offer_kappa` fit to 60437. Path employer in 2028 should come in near -1.8M, not the fitted static -2.1M (at `s14`: -2.10 static, -1.76 on the path), which raises insured.

## Scored items (each its own verdict)

CBO deficits are total (on- plus off-budget, $M by fiscal year), which matches the ledger's employer-exclusion line (income tax and both sides of FICA, OASDI included). Model fiscal years use `ledger_fiscal()`: FY t = 0.75 CY t + 0.25 CY t-1.

**61734, permanent (CBO assumed enactment September 30, 2025):**
1. **Net federal cost, FY2028-35.** CBO deficit $294.5B (30,382; 31,154; 32,814; 35,120; 38,754; 40,285; 42,044; 43,922). Model: FY2028-35 from CY2027-35 net. PASS if within ±10% ($265.0B to $323.9B). FY2028 starts after CBO's 2026 ramp (2.0M insured in 2026 against 3.5M in 2027) and the 2027 quarter in FY2028 is near full effect.
   - Reported, not scored: FY2026-35 ($349.8B; the model has no 2026 ramp, so it runs high there by construction); net by year; net/gross against CBO's deficit-to-inferred-gross 0.81.

**S.3385, temporary through 2028 (CBO assumed enactment December 15, 2025):**
2. **Insured, 2028:** CBO +4.0M. PASS within ±10% (3.60 to 4.40).
3. **Marketplace, 2028:** CBO +6.2M. PASS within ±10% (5.58 to 6.82).
4. **Benchmark premium, 2028:** CBO -9.0%. PASS within ±1.5 points (-10.5% to -7.5%).
5. **Net federal cost, credit years 2027-28.** Model: CY2027 + CY2028 net. CBO deficit FY2027-35 $66.13B (30,440; 29,566; 6,328; 316; -653; 177; -32; -9; -3). CBO's timing convention is not identified, so two comparators are registered:
   - **A = $66.13B**, FY2027-35 as printed. It holds a spillover from 2026 (an October-December 2026 quarter, or tax-year 2026 filing revenue), which pushes it up, and the post-2028 tail (FY2029 outlays -$2.8B as lower post-expiry premiums cut baseline credits; FY2031 -$0.65B), which nets negative in dollars and pulls it down.
   - **B = $60.54B** = A - 16.768/3, removing the 2026 spillover under the ledger's own 0.75/0.25 convention (CBO's FY2026 = 0.75 x CY2026, so CY2026 = 22.36 and a quarter of it falls in FY2027).
   - Verdict: **PASS** if within ±15% of both ($56.2B to $69.6B); **FAIL** if outside ±15% of both (below $51.5B or above $76.0B); **INDETERMINATE** otherwise ($51.5B to $56.2B, or $69.6B to $76.0B). The ±15% covers the residual window differences, the BHP/1332 gap and baseline vintage.
   - Reported, not scored: CY2026-28 model total against CBO's FY2026-35 $82.9B (the model's 2026 is a full year; CBO's is +0.4M insured); Medicaid (+0.4M) and outside-marketplace nongroup (-0.5M) in 2028; employer -2.1M (fitted).

## Known gaps stated in advance

- CBO's deficits include Basic Health Program and section 1332 pass-through payments (60437: $17B over ten years, about 5% of the deficit). PROMPT has no BHP or 1332 line.
- No credit split into outlays and revenue on the path; marginal tax rates held at 2026 (only the exclusion index moves); Medicaid at CBO's average cost by group.
- Baseline vintage: CBO's estimates use their own baselines (August 2025 for 61734, unstated for S.3385). The model aligns to February 2026 for both.
- The path ledger does not split the exclusion line into income tax and OASDI, so CBO's off-budget line (61734 FY2028-35 $38.9B; S.3385 $5.1B) is not compared. A rough figure (about 0.38 of the exclusion gain) is noted in the results, unscored.
- P.L. 119-21 sec. 71301 is off by default; the alignment absorbs it (the 71301 arm moved gross -0.1%).

## Outputs

`choice_model/analysis/cbo_comparison_score.R` (reads the run's CSV, writes `results/cbo_comparison/`), memo `docs/research/results/cbo_comparison_results.md`, and a scorecard row in `vintage61734_path_results.md`.
