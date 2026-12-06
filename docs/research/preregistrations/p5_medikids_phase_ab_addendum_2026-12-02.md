# MediKids Phase A and Phase B: D28 addendum (2026-12-02)

Addendum to `p5_medikids_stage1_prereg.md` (commit 2505827) and `p5_medikids_stage2_prereg.md`. Filed after the fact: every Phase A and Phase B change below was designed and run AFTER the pre-registered Stage 1 and Stage 2 batches (D62) had been seen. They are post-hoc refinements, not pre-registered estimates. Numbers from them must be cited as such.

## 1. Why they are post-hoc

The pre-registered batches showed three surprises: ESI-to-Medicaid crowd-out driven by the `base_cell` taste rule (Stage 1 dESI -18.0M), dual ESI + Medicaid children dominating the response once the taste rule was softened, and an adult uninsurance rise in Stage 1. Phase A (Wave 2, `a6a3986`) and Phase B (Wave 3) changed the model to address them after seeing them. That is a refit risk under D28, even though no parameter was tuned to hit a CBO score.

## 2. Mechanisms added (all default OFF)

| Phase | Switch | Mechanism | Parameter source |
|---|---|---|---|
| A | `ledger_age_19_25_ratio` | 19-25 Medicaid cost = 0.5437 x 19-64 per-enrollee cost | Base-file MEPS `hs_mean` ratio (computed in repo), not CMS data |
| A | `new_mcd_rule = "anchored_decay"` | New-Medicaid taste anchored at `f_138_250`, decaying 0.50 per 100% FPL | Chosen shape, not estimated |
| A | ECD1 wraparound, `ledger_dual_cost_share` | Dual children cost 25% (15%, 35%) of a full Medicaid enrollee | Assumption, bracketed |
| A | `ledger_esi_budget_split`, `ledger_chip_reading = "state"` | On-/off-budget ESI offset; state CHIP separate-program shares | Statutory payroll rates; state CHIP shares are a 0.45 combination-state proxy |
| B | `esi_ee1_tier` | Employee-plus-one ESI tier | Wave 3: 0.70 assumed. Wave 4: AHRQ MEPS-IC 2025 private sector, Tables I.E/I.D: contribution 0.653, premium 0.681 |
| B | `ecd_cal_mode = "target"`, `g_dual` | Scalar dual-coverage shifter solved so base dual children = 1.51M | Calibrated to an imputed (v4) base dual count |

## 3. What remains unverified

1. **Voluntary vs automatic enrollment.** S. 5037 enrolls children automatically; the model treats coverage as a choice with a taste shifter. Crowd-out and dual counts depend on that framing and on `g_dual`.
2. **Phase-in and timing.** Static CY2026; no two-year delay or 10-year path.
3. **Taste anchor.** `anchored_decay` anchor cell was not varied; `donor_cell` gives materially higher federal cost.
4. **Dual cost share.** No source for 25%; reported as a 15% to 35% bracket.
5. **Base dual count.** 1.51M comes from the v4 coin-flip imputation; v5a (household-coherent draw) not used in Phase B.
6. **Held-out comparison.** None run; no CBO MediKids score exists.

## 4. Rule going forward

Phase A and B outputs may be shown as diagnostics with this addendum cited. Any new MediKids headline needs its own pre-registration committed before the run.
