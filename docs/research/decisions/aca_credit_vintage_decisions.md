# D34 below-400% credit per enrollee: is the $3.31B credit term price vintage? Design decisions

December 7, 2026. Reviewed (Reviewer2 ruling 14, approve with changes; all must-fixes applied). Queue item 1 in `d34_working_notes/hypothesis_tracker.md` (hypothesis 8). Scoping: `d34_working_notes/programmer_scoping_credit.md` (no runs).

**Question.** Below 400% of projected-income FPL, PROMPT's credit per added marketplace enrollee is $6,994 (proportional allocation, `results/aca_ptc_reconciliation/cbo_comparison.csv`) against CBO's $6,196 (CBO letter 60437 Table 3, $7,510 nominal 2025-2034 mean divided by the model's premium index 1.212). Valued at the model's 4.15M entrants, the difference is the +$3.31B credit term. CBO's figure is priced on its June 2024 baseline. The question is how much of the 12.9% gap is the 2024-vintage premium level and how much is left for model behavior (who enters, and at what credit).

**What kind of check this is.** An accounting check of the model against a projection, not a test against observation, and not held out:
- CBO's figure is a projection, not data. A match says the two models agree once priced alike, not that either is right.
- **Seen before registration.** Session 15c t8b (`docs/research/session15/session15c_t8b_report.md`) ran the s14 model at `prem_scale` 1, 0.90, 0.85 and 0.80. Below 400% it found 4.49M entrants at $6,931 (ratio 1.12 to CBO), and ratios of 0.98 at 0.90 and 0.92 at 0.85, with entrants flat (4.53M, 4.54M). D34 never carried this forward. d72 differs from s14 (per-member family tier constants, refit beta, theta and kappas; D72/D73) and its scale-1 figures differ (4.15M, $6,994), so this is a replication on the current default, with the result largely expected.
- The fine-band trace at scale 1 (`results/aca_ptc_reconciliation/trace/decomposition_by_band.csv`) has been seen: entrant mean credit falls from $8,414 (100-149%) to $5,579 (300-399%).

**Premium-scale equivalence (inherited, not re-derived).** t8b derived, from proxy vintages and not from any CBO premium table, that CBO's 2024-vintage 2026 benchmark is about 0.85 of the actual 2026 level under an extension; dividing by the model's own enhanced-case benchmark response (phi about 0.95) gives a matching base scale of about 0.89, range 0.85 to 0.92 (D29). No CBO June 2024 publication on hand tabulates a benchmark premium (`references/baselines/2024-06_cbo_60039/download_info.txt`). Every label below is conditional on this range. phi is taken at the matched scale: at 0.90 t8b's phi was 0.946, giving 0.85 / 0.946 = 0.90. The run reports d72's phi at each scale and 0.85 / phi(0.89), no verdict.

**Seen before registration (Reviewer2 ruling 14, post hoc arithmetic on the committed d72 trace).** Below-400% entrants at scale 1: benchmark $8,427, required contribution $1,287, cap cut $146 and floor $1 per person. Holding entrants and phi fixed, r_static(s) = (8,427s - 1,434) / 6,196: 1.020 at 0.92, 0.979 at 0.89, 0.925 at 0.85, 0.897 at 0.83; break-even s* = 0.905. The run adds only the behavioral residual (entrant mix, phi, cap and floor, offer response).

**Model runs.** d72 default, base file v4, `cm_params("d72", prem_scale = s)` for s in {1, 0.85, 0.89, 0.92}. For each: re-read the base file, `calibrate_baseline(..., current_law_2026)` (re-solves shifters and R0 at the new scale), `score_policy(base, list(sched_scen = enhanced, offers = list(mode = "perm")), include = c("state", "eval"))`, then `aca_ptc_accounting()` unchanged. Projected-income FPL, `right = FALSE` bands, proportional allocation of scenario credit dollars to positive unit-level marketplace gains, exactly as the reconciliation. One thread-pinned R process, about 90 seconds per scale. New script `choice_model/analysis/d34_prem_scale_credit.R`, written and reviewed before running, committed before running. No shared code edited; `prem_scale` default stays 1, so the OFF path is untouched.

**Guard.** At s = 1 the script stops unless lt400 `positive_mkt_gain_m` = 4.15351220231563 and `proportional_ptc_B` = 29.0507924588348 (tolerance 1e-6) and the reconciliation's total `change_B` = 48.5505051706 reproduce. At other scales the accounting's internal checks and `guard_model` must pass.

**Primary quantity.** r(s) = model lt400 credit per added enrollee at scale s / $6,196.37. Primary scale 0.89.

**Rule (at s = 0.89).**
- **Price vintage:** r(0.89) in [0.95, 1.05]. The credit term is not evidence of a model error; it is removed from the D34 list of behavior gaps.
- **Residual excess:** r(0.89) > 1.05. Part of the credit term survives matched prices; trace it by fine band, age and unit type.
- **Over-accounted:** r(0.89) < 0.95. At matched prices the model's below-400% entrants carry less credit than CBO's, The residual credit term is negative and the count term carries more than the whole below-400% gap. Readings this check cannot separate: a lower-credit entrant mix than CBO's (younger, higher income within the band, more children per enrollee, lower-premium areas), or a scale equivalence that overstates the vintage gap.
- **Break-even scale:** s*, where r = 1, by linear interpolation between the bracketing run scales. Label "within the supported range" if 0.85 <= s* <= 0.92, otherwise "outside". No three-scale agreement label: r moves about 1.36 per unit of s (d72 entrant benchmark $8,427 / $6,196), so the range spans about 0.095 in r, nearly the whole band.

**Margin rationale.** The ±5% band is a tolerance about the size of two uncertainties. (i) Conventions, all one-sided (each raises CBO's figure): the income index (1.163, $6,457) lowers r by 4.0%; growing the contribution by the income index lowered t8b's ratio by about 0.02; a ten-year reading with a full 2025 year lowers r by about 0.02 through the price index (the year divisor cancels per person). CBO rounds means to $10. (ii) Scale: ±0.035 in s moves r by about ±0.05. All scales share one sample, so r(s) - r(1) is nearly free of sampling noise; no jackknife.

**Secondary (registered, no verdict).**
1. lt400 entrants (M), credit dollars ($B), count term and credit term at each scale, valued as in the reconciliation.
2. Only if the label is residual excess or the behavioral residual exceeds 0.02 in absolute value (Reviewer2 ruling 14, optional, adopted): fine-band entrants and mean credit (lt100, 100-149, 150-199, 200-249, 250-299, 300-399) at s = 1 and 0.89, with the share of the r change that comes from per-person credit within bands versus band mix.
3. Under the same condition: lt400 entrant credit by unit type (no children / children) and age of the oldest covered member (under 35, 35-49, 50-64) at s = 1 and 0.89.
4. Gross PTC change, marketplace change, insured change, offers lost, base R0 and enhanced-case phi at each scale, to show what else moves.
5. r_static(s) = (8,427s - 1,434) / 6,196 from the committed d72 trace (`trace/cuts.csv`, side entrant, lt400), and the behavioral residual r(s) - r_static(s).
6. The dollar credit term at matched prices, (credit per person(s) - $6,196) x N(s), beside the count term. Flag "composition-shifted" if N(0.89) moves more than 5% from 4.15M.

**Sensitivities (no verdict).**
- **R0 held:** each scale also run with `spend_scale = s / 1.1253`, so claims scale with premiums and base R0 stays at its d72 value (as Config A, D29, did). This also scales the spending draws in utility (out-of-pocket cost, theta debt, kappa), so it changes fitted d72 behavior; the primary leaves claims unscaled, as t8b did.
- **Benchmark level:** s = 0.83 (0.89 × 0.93), for the case where the base file's benchmark is about 7% above actual (model $671 against KFF's $625 a month at age 40; weights not matched; `d34_working_notes/conductor_trace_read.md`).
- r at 0.89 against CBO converted with the income index ($6,457).

**What any outcome does.** No parameter, default or fixture changes. The d72 refit was fitted at scale 1; nothing is refit to this result (rule 3). The count term ($2.32B at the nine-year reading, 4.15M against CBO's 3.78M; $4.66B at the ten-year reading, against 3.4M) is not addressed here and stays with hypothesis 8. D34 stays open.

**Outputs.** `results/aca_ptc_reconciliation/credit_vintage/` (`by_scale.csv`, `fine_band.csv`, `cuts.csv`); log in `choice_model/output/` (gitignored). Results memo `docs/research/results/aca_credit_vintage_results.md`.
