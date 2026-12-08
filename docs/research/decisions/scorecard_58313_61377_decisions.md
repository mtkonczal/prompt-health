# Scorecard rows 58313 (family glitch) and 61377 (Medicaid-loser allocation): decisions (D28)

December 8, 2026. PROMPT v0.1.10 (`d72`). Finish line item 1 (vintage test and scorecard). Owner direction 2026-12-08: "Yes, scorecard rows." Registered before running, with `docs/research/preregistrations/scorecard_58313_61377_expectations.md`.

Both rows were tested before at `s14` (v0.1.9): the family glitch in session 15 (`docs/research/session15/session15_t3_report.md`) and the Medicaid-loser allocation in the Phase 3 blind test (D45, `docs/research/results/p3_blind_A_20261129_002653.md`). Those results are disclosed as already seen. This registration reruns both at `d72` with nothing refit and nothing changed in the scenario definitions, so the scorecard cites the current model.

## Row 1: CBO 58313, family glitch fix (July 2022 letter to Crapo, Table 4)

**What CBO prints.** Finalizing the proposed family glitch fix, against the May 2022 baseline (original ACA schedule): nongroup +0.9M, employer -0.6M, uninsured -0.4M, Medicaid/CHIP +0.1M, each an average over 2023-2032. Outlays by FY ($M, FY2022-32): 0; 1,622; 2,236; 4,259; 4,595; 4,679; 4,879; 5,327; 5,608; 5,225; 5,278 (total 43,708). Revenues +$10.1B (lost employer exclusion), deficit +$33.6B.

**Model scenario (unchanged from session 15, mode 1).** The fix is current law in PROMPT. The baseline is the pre-2023 rule (`family_glitch = "1"`: the worker's self-only contribution decides family affordability; families observed reporting subsidized coverage keep the credit), with family shifters recalibrated to the same observed 2026 coverage. The policy recomputes family credit eligibility under the 2023 rule with the glitch-calibrated shifters. Reported paths: static, household-only premium loop, and permanent offer response (`offer_kappa`). **The scored path is the permanent offer response.** Outlay measure: the full credit including the "worker on self-only employer plan, family on the marketplace" alternatives (SM1/SM2), as in session 15. Mode 2 and the reverse direction are not rerun (mode 2 was rejected as a reading at 3x CBO; the reverse is a sensitivity).

**Ramp adjustment (revised after review).** CBO's coverage numbers average 2023-2032; the model's 2026 is a steady-state year, so raw averages understate the target. The outlay ratio (mean FY2023-32 over mean FY2025-32, 0.878) mixes the coverage ramp with nominal growth (about 3% a year, worth about 0.966 on its own) and FY timing (FY2023 includes three months before the rule). Net of growth the coverage ramp is about 0.91 (0.91-0.93). **Factor used: 0.91.** Steady-state targets: nongroup +0.99M, employer -0.66M, uninsured -0.44M, Medicaid +0.11M. That coverage ramps like growth-adjusted outlays is assumed, not tested.

**Scored items (four, each its own verdict).** PASS if within ±35% of the steady-state target, with a ±0.10M floor for rounding of CBO's one-decimal figures:

| Item | Target | PASS band |
|---|---:|---|
| Nongroup (marketplace + outside) | +0.99M | 0.64 to 1.34 |
| Employer | -0.66M | -0.89 to -0.43 |
| Uninsured | -0.44M | -0.59 to -0.29 |
| Medicaid/CHIP | +0.11M | 0.01 to 0.21 (floor binds) |

**Cost is reported, not scored (review).** Two biases push the model above CBO's FY2026 outlay ($4.6B) even if the model were right: CBO priced 2026 with its May 2022 premium projection, while actual 2026 benchmarks are roughly 20% higher, which is worth roughly 25-30% more credit because the credit is benchmark minus a fixed contribution (rough, not sized); and CBO's $43.7B is direct spending, which may include Medicaid/CHIP for the +0.1M, with the credit's tax-liability portion of unclear treatment. A correct model could land at 1.25-1.5x. Reported: annual credit outlay change against $4.6B (FY2026) and $5.0B (FY2025-32 mean), and credit per net new nongroup enrollee against CBO's about $4.6k ($4.6B / 0.99M). Also reported: benchmark premium change, offers lost, persons newly eligible, and the reverse direction (fix-calibrated base, glitch re-imposed, household-only, sign flipped) as an unscored sensitivity to the direction of shifter absorption.

**Held-out status.** No CBO number enters the run. The glitch-calibrated base is a structural assumption (observed 2026 coverage is attributed to the pre-2023 rule), not a fit. Disclosed: offer holders come from the fix-calibrated families, as in session 15.

**Not tested:** the revenue offset (no tax ledger), the proposed-rule versus final-rule detail, and 2022 inputs (the 2022 microdata, premiums and baseline are not on file).

## Row 2: CBO 61377 (May 2025, Medicaid options) and 61837 sec. 71119: where Medicaid losers go

**Unchanged from the Phase 3 protocol** (`docs/research/preregistrations/p3_preregistration.md`, D31a): same switches (`p3_switch_a()` all expansion states, seed 20261128; `p3_switch_b()` defaults), same statistic definitions (scope total, band ALL, annual MAGI FPL, unit_set all, esi_priority), same grading bands, `shifter_rule = "base_cell"`, no offer response, premium loop solved. Only the preset changes: `cm_params()` (`d72`) replaces `s14`. The statistic helpers are sourced from the archived `p3_blind_run.R` so the definitions are byte-identical; the provenance pins (protocol blob `f397e37`, `17_switches.R` blob `29b956b`) and the count gate are re-asserted. **This is a re-run, not blind:** the s14 grades (0.634 FAIL, 0.880 PASS) were seen.

- **Switch A (expansion repeal) against 61377 options 1-4 and 61837 sec. 71115:** s_UN = uninsured gain / Medicaid loss. PASS 0.38-0.56; PARTIAL 0.32-0.38 or 0.56-0.62; FAIL otherwise.
- **Switch B (sec. 71119 work requirements):** all three needed: denied persons' subsidized marketplace exactly zero; net unsubsidized marketplace / L at most 0.03; s_UN at least 0.80.

**Not tested:** 61377's dollar offset ($150B of employer and marketplace cost against an $860B Medicaid cut): PROMPT has no Medicaid spending ledger. Levels are not graded (the switches remove eligibility for all expansion adults; CBO's options are partial state responses).

## What a result can and cannot claim

A pass on a row 1 item says that, at 2026 inputs and with no parameter fit to this rule, PROMPT's response to the family glitch fix lands within about a third of CBO's steady-state allocation on that margin. A pass or fail on row 2 is about the allocation of people who lose Medicaid, not its level. Neither row tests CBO's 2022 or 2025 baselines.

## Script and outputs

`choice_model/analysis/scorecard_58313_61377.R <row>` with row `glitch`, `switchA` or `switchB`, one process at a time. Outputs to `results/scorecard/` (CSV of statistics, a log). Results memo: `docs/research/results/scorecard_58313_61377_results.md`; rows added to the scorecard table in `docs/research/results/vintage61734_path_results.md`.
