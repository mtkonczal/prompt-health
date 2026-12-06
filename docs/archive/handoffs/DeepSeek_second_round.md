# DeepSeek second round: Medicaid and off-exchange fixes (session 14)

Record of the second DeepSeek working session on this project, 2026-11-26. This session executed task 1 of `second_next_steps.md`: build the Medicaid (M4) and off-exchange (O4) fixes together, then refit β, θ and κ.

Written for the next AI (and the owner) so nothing has to be reconstructed from the run logs. The authoritative plan is still `PROGRESS_PLAN.md`; this file is the session's own report.

---

## 1. What this session did, in one paragraph

The model missed two held-out coverage responses that session 13 had diagnosed: Medicaid/CHIP was about +0.2M against CBO's +0.5M, and off-exchange nongroup was about zero against CBO's -0.5M. I implemented session 13's two fixes behind switches, verified they were no-ops with the switches off (bit-identical to commit 1c6c78a), then turned both on and refit θ (to R0 1.035), β (unchanged) and the two offer κ values. Medicaid now matches CBO exactly; off-exchange improves to about -0.2M but does not reach -0.5M. Everything is committed as `0f529ce`.

---

## 2. What I ran

Every R command was run from the project root with threads pinned (`OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1`). The machine was under a system `mediaanalysisd` load for the whole session, so each R step ran about 1.5 to 2 times slower than alone. Logs and progress files are in `choice_model/output/` (the `s14`-tagged files).

### 2a. Identity check (before touching anything)

```
git archive 1c6c78a choice_model/R | tar -x -C /tmp/ref_R
Rscript choice_model/tests/check_defaults_identity.R /tmp/ref_R/choice_model/R new
Rscript choice_model/tests/check_defaults_identity.R /tmp/ref_R/choice_model/R legacy
```

Both configs printed `IDENTICAL`. This confirms the two fixes are no-ops with their switches off. (The first `new` run was thrown away because I had archived `HEAD` instead of the correct reference commit `1c6c78a`; the `legacy` config needs the pre-session-11 code, where the default was P2.)

### 2b. Profile (one calibration, mandatory before long runs)

```
HISIM_MCD_BAR=1 HISIM_OFF_DOMINANCE=1 Rscript choice_model/analysis/fit_joint.R point 1.05e-3 0.027
```

About 4.3 minutes for one point. Result at β 1.05e-3, θ 0.027 with both fixes on: R0 **1.029**, premiums -5.82%, insured +4.44M, marketplace +5.54M. R0 had dropped from 1.035, because M4 removes costly single Medicaid reporters from the credit-eligible pool.

### 2c. θ scan (find the R0 1.035 value)

```
HISIM_MCD_BAR=1 HISIM_OFF_DOMINANCE=1 HISIM_PROGRESS_TAG=_s14 \
  Rscript choice_model/analysis/fit_joint.R pairs 1.05e-3,1.05e-3,1.05e-3 0.027,0.030,0.033
```

| θ | R0 | Benchmark | Insured | Marketplace |
|---|---|---|---|---|
| 0.027 | 1.029 | -5.82% | +4.44M | +5.54M |
| **0.030** | **1.035** | -6.04% | +4.45M | +5.55M |
| 0.033 | 1.040 | -6.25% | +4.45M | +5.55M |

θ = 0.030 restores R0 to 1.035. (The three points in one line are the three β values in `pairs`, all 1.05e-3 here; the three rows are the three θ values.)

### 2d. κ sweep (see the full composition)

```
HISIM_MCD_BAR=1 HISIM_OFF_DOMINANCE=1 HISIM_FIT_BETA=1.05e-3 HISIM_FIT_THETA=0.030 \
  HISIM_PROGRESS_TAG=_s14 Rscript choice_model/analysis/fit_offers.R points 0 1.0e-4 1.2e-4 2.4e-4 2.6e-4 2.8e-4
```

| κ | Employer | Marketplace | Medicaid | Outside | Insured | Benchmark |
|---|---|---|---|---|---|---|
| 0 (household) | -1.20 | +5.55 | +0.36 | -0.26 | +4.45 | -6.04% |
| 1.0e-4 | -2.13 | +5.97 | +0.42 | -0.23 | +4.03 | -5.56% |
| 1.2e-4 | -2.31 | +6.06 | +0.43 | -0.22 | +3.95 | -5.46% |
| 2.4e-4 | -3.45 | +6.58 | +0.50 | -0.19 | +3.43 | -4.89% |
| 2.6e-4 | -3.64 | +6.67 | +0.51 | -0.19 | +3.35 | -4.75% |

Changes in millions. This is where the story showed up clearly: Medicaid rises to +0.50M with the permanent κ (CBO +0.5), and outside sits at about -0.2M (CBO -0.5).

### 2e. Exact κ fits

```
HISIM_MCD_BAR=1 HISIM_OFF_DOMINANCE=1 HISIM_FIT_BETA=1.05e-3 HISIM_FIT_THETA=0.030 \
  HISIM_PROGRESS_TAG=_s14perm Rscript choice_model/analysis/fit_offers.R fit -3.5 2.0e-4 3.0e-4
HISIM_MCD_BAR=1 HISIM_OFF_DOMINANCE=1 HISIM_FIT_BETA=1.05e-3 HISIM_FIT_THETA=0.030 \
  HISIM_PROGRESS_TAG=_s14temp Rscript choice_model/analysis/fit_offers.R fit -2.1 7e-5 1.5e-4
```

Permanent κ = **2.450e-4** (employer -3.50M), temporary κ = **9.753e-5** (employer -2.10M).

### 2f. Final validation (the task's done-when requirement)

```
HISIM_OFFERS=1    Rscript choice_model/validation/validate.R     # permanent
HISIM_OFFERS=temp Rscript choice_model/validation/validate.R     # temporary
```

Both run at the new defaults (no `HISIM_MCD_BAR`/`HISIM_OFF_DOMINANCE` needed, they default on).

---

## 3. What I concluded

New defaults (D19): β **1.05e-3** (unchanged), θ **0.030** (was 0.027), permanent κ **2.45e-4** (was 2.52e-4), temporary κ **9.75e-5** (was 1.07e-4), M4 and O4 both ON. `HISIM_DEFAULTS=p2` restores the old default; `HISIM_MCD_BAR=0 HISIM_OFF_DOMINANCE=0` turns off just the two fixes.

Final composition, enhanced credits vs current law, millions (CBO in parentheses):

| Measure | Permanent, κ 2.45e-4 | CBO 60437 | Temporary, κ 9.75e-5 | CBO S.3385 2028 |
|---|---|---|---|---|
| Insured | +3.41 | +3.4 | +4.04 | +4.0 |
| Marketplace | +6.60 | +6.9 | +5.96 | +6.2 |
| Medicaid/CHIP | **+0.50** | +0.5 | **+0.41** | +0.4 |
| Outside | -0.19 | -0.5 | -0.23 | -0.5 |
| Employer | -3.50 | -3.5 | -2.10 | -2.1 |
| Benchmark | -4.87% | (61734: -7.6%) | -5.57% | -9.0% |
| Base loss ratio R0 | 1.035 | (insurers 1.03) | 1.035 | |

Verdict against the task's done-when criteria:

- **Medicaid about +0.5M (60437) and +0.4M (S.3385): met.** +0.50M and +0.41M.
- **Off-exchange about -0.5M in both: not met.** -0.19M and -0.23M. Improved from roughly zero, but about 0.3M short.
- **Insured, employer stay at CBO's: met.** +3.41M / +4.04M and -3.50M / -2.10M.
- **Marketplace stays at CBO's: short by about 0.3M** (+6.60M / +5.96M), the mirror image of the outside miss.
- **validate.R rerun with offers permanent and temporary: done.**
- **New values become defaults, decided, recorded, old config reachable by a switch: done.**

---

## 4. What I found

### 4a. The Medicaid fix works, and it is exactly the code inconsistency session 13 said it was

M4 (make singles' credit test exclude anyone flagged Medicaid/CHIP-eligible, `ptc_base_elig & !elig_mcd`) closes the whole Medicaid miss by itself: +0.50M (60437) and +0.41M (S.3385), against CBO +0.5M and +0.4M. It flags 3.86M single Medicaid reporters losing credit eligibility, as family members already do. No other lever was needed.

### 4b. The off-exchange dominance gets halfway, not the full -0.5M

Session 13's counterfactual "O4" (dominance for the newly credit-eligible only, applied at the solved premiums, no base-year recalibration) had sized the effect at -0.45 to -0.50M. The structural version the task asked for (dominance for every credit holder, applied in the base year with observed off-marketplace holders relabeled marketplace, then recalibrated) lands at -0.19M to -0.23M instead.

The reason: the base-year relabeling lowers the base outside level toward CBO's 3.1M, and the recalibrated shifters then hold less outside probability on credit-eligible cellmates. So the scenario change is smaller in magnitude even though the scenario outside *level* is close to CBO's. What remains is the single-risk-pool premium cut refilling outside with unsubsidized buyers above 400% FPL and employer offer-losers (session 13's O1 decomposition held outside premiums at base and got -0.61M, so the pass-through is worth about +0.4M). That residual maps one-for-one onto the marketplace shortfall: the 0.3M who stay outside are the 0.3M missing from marketplace.

This is the one place I did not hit the stated target, and I recorded it honestly rather than hiding it. The base-year version does not overshoot, which was the failure mode session 13's O3 had flagged.

### 4c. The premium gap is untouched by these fixes

-4.87% (permanent) and -5.57% (temporary) against CBO -7.6% and -9.0%. That was expected: these fixes change *who* is credit-eligible and the outside choice set, not the selection strength that drives the benchmark premium. The premium gap remains the step-6 item (plan-generosity spending adjustment, then `spend_scale` back to 1).

### 4d. The base-year marketplace grew slightly

Base-year modeled marketplace is 14.56M (was 14.3M), up by the off-marketplace holders relabeled into it. The OEP income-pattern correlation is 0.41.

---

## 5. What I flagged as changing empirical meaning

- 3.86M single Medicaid reporters lose credit eligibility (M4).
- Base-year off-marketplace holders with a current-law credit are relabeled marketplace (O4), so the base outside count falls toward CBO's 3.1M.
- Newly credit-eligible units cannot buy off-exchange (O4).
- θ up from 0.027 to 0.030; κ down from 2.52e-4 / 1.07e-4 to 2.45e-4 / 9.75e-5.

One stale artifact to be aware of: the projection years (`run_projection.R`) were **not** rerun after this refit, so their session-12 numbers (in `choice_model/README.md`, "Projection years 2027-2036", and D18) are out of date until they are. The base-year shifters changed, and the projection fixes shifters per person.

---

## 6. Recommended next steps

In order of value, and consistent with `second_next_steps.md`:

1. **Task 2, cost matching (rank 1).** This is now cheap and was never done: compare the model's premium-tax-credit outlays with CBO 60437's decomposition (new enrollees average $5,370, 89% of the cost increase, 69% below 400% FPL), and the 61734 and S.3385 deficit paths. The credit outlays are already computed in the run scripts; `analysis/premium_coverage_check.R` is the tool. Do this before anything else, because every pre-score needs dollars.

2. **Decide on the off-exchange residual.** The structural dominance gets -0.2M, not -0.5M. Options: (a) accept and document it, (b) try holding outside premiums at base (O1) as an explicit modeling choice, or (c) revisit whether the base-year relabeling should be smaller (it currently relabels all current-law-credit holders, which puts base outside at about 2.76M, below CBO's 3.1M). This is worth one session of thinking, but it is a 0.3M coverage residual, smaller than what the cost task will expose in dollars.

3. **Task 3, two more held-out scores (ranks 2 and 4).** Family glitch mirror image (58313 Table 4) and applicable-percentage indexing (61734). Both are cheap, base-year tests, and neither is used in the fit. Do them before the projection re-run so they test the refit.

4. **Re-run the projection years** on the new defaults, then task 4 (transition layer) and task 5 (baseline drift) if year-by-year scores matter.

5. **Task 6 (plan-generosity, then `spend_scale` 1).** This is the remaining structural item behind the premium gap, and the owner has already said to return `spend_scale` to 1 once it exists.

---

## 7. Files changed, commit 0f529ce

- `choice_model/R/00_params.R`: θ 0.030, κ 2.45e-4 / 9.75e-5, `mcd_credit_bar` and `off_dominance` switches (default ON for the s11 config, OFF under `HISIM_DEFAULTS=p2`).
- `choice_model/R/03_singles_data.R`: M4 in `build_singles()`, O4 base-year relabeling.
- `choice_model/R/04_utility.R`: O4 in `cm_availability()`.
- `choice_model/R/08_family_utility.R`: O4 in `fm_availability()`.
- `choice_model/R/10_premium_loop.R`: O4 re-applied after the observed-choice forcing in `eval_both()`.
- `choice_model/R/11_employer_offers.R`: M4 in `eo_singles_no_offer()` (signature now takes `prm`), O4 in `eo_f_eval()`.
- `choice_model/analysis/medicaid_outside_diagnosis.R`: one-line signature fix so the historical analysis script still runs against the new code.
- `choice_model/tests/test_core.R`: new default expectations and switch-override tests.
- `choice_model/README.md`: new section "Medicaid and off-exchange fixes (session 14)".
- `PROGRESS_PLAN.md`: section 0 handoff, D19, section 5 status, section 7 items 4c/4d, section 10 log.
- `timeline.md`: session 14 row, run table, cost row, log entry.

Outputs committed under `choice_model/output/`: the θ grid, profile point, κ sweep and fit CSVs, the four validation CSVs, and the `s14` progress files.
