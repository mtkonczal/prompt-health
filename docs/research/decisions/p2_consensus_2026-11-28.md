# Phase 2 design decisions: reviewer consensus (2026-11-28)

Reviewer: Claude Opus 5.5 (t39). Second opinion: Gemini 4 Neon (High), Antigravity pane t3d, read-only.
Input: `choice_model/output/p2_design.md` on branch `p2-scenario` (programmer, Sonnet 5.5).
Status: reviewer consensus. Items marked OWNER await Mike's confirmation before the Phase 3 blind test is pre-registered.

## Decisions

1. **Shifter rule for members whose eligibility changes [EM, OWNER].** Headline = Option A (`base_cell`: base-year cell shifters carried over). Sensitivity rules B (`donor_cell`) and C (`neutral`) apply to the MKT and OFF shifters only, never ESI (Medicaid-eligible workers already had ESI alternatives in the base, so `delta_ESI` is identified on the right band). C is not presumed a lower bound until calibrated deltas are printed (allowed before pre-registration; reveals nothing about test outcomes). Option D (finer calibrated types) rejected: not identified in base data. Grounding: CBO keys nongroup shifters to demographic/income cells, not prior Medicaid status (Neon cites `calc_U_nongroup_hiu1.sas:459-504`, `calc_U_ESI_Fpo_hiu2p.sas:538-545`; not independently re-read by the reviewer).
2. **GNL alpha.** Keep base-year alpha (`alpha_rule = "base"`). Optional recompute sensitivity must fall back to base alpha where `den == 0` (`08_family_utility.R:274`).
3. **FPL bands [OWNER].** Primary comparison on annual MAGI FPL (`pe_aca_magi_fpl_pct`); `fpl_cell` secondary. Known structural difference, pre-registered and NOT fixed before the blind test: displaced Medicaid enrollees keep `fpl_proj = fpl`, so those at 50-100% FPL get no PTC, while `alternate_coverage_rates.yml` shows 36.8% marketplace there. Success thresholds judged on 0-50, 100-138, 138-200, 200%+ bands; 50-100% reported with the gap explained. The aggregate uninsured share vs. CBO 61377 (44-50%) is reported both all-bands and excluding 50-100% (Neon's addition). An income-projection imputation for displaced Medicaid losers is a later, separately labeled sensitivity.
4. **Switch B (P.L. 119-21 sec. 71119).** Bars the PTC (and so CSR) only; unsubsidized marketplace and off-exchange purchase remain available (CBO 61837 p. 6 supports the PTC bar only. CORRECTION 2026-11-28: the CBO 61506 p. 4 citation does not cover sec. 71119; unsubsidized purchase is an assumption pending the statute check). Enacted statutory text needs a human primary-source check before publication (scope: IRC 36B only vs. ACA 1312; member vs. tax-unit bar; duration). Diagnostics report unsubsidized MKT/OFF separately.
5. **Observed-alternative forcing.** Gate base forcing on scenario eligibility only (singles `04_utility.R:166-172`; families `10_premium_loop.R:103`, `11_employer_offers.R:136`); bit-identical when eligibility is unchanged. Do not re-run `fm_observed_alt()` in scenarios. Log forced-over-budget counts in diagnostics. A stricter `base_forced & C_scen <= C_base` rule is not adopted now.

## Bugs adopted into Phase 2 (from Neon, reviewer-verified where noted)

- `eo_scenario()` computes `w_base` from the state it is passed (`11_employer_offers.R:253`, verified): base WTP must come from `base_cal`, not the scenario state.
- One shared PTC-eligibility helper reading `ptc_barred`, used by `03_singles_data.R` and `eo_singles_no_offer()` (`11_employer_offers.R:101-102`).
- `build_scenario_state()` asserts: `medicaid_chip_elig_rules` never TRUE where `_hisim` is FALSE; held-constant membership and row order (`pid`, `hiu_id`) identical to base.
- `score_policy()` coverage: state whether totals exclude held-constant persons, return held-constant Medicaid counts, and split `changed_only` vs. `unchanged_spillover`.
- `ptc_barred`-only HIUs rerun `fm_ptc_eligibility()` only (moments, claims, type counts, shifters invariant).
- `solve_premiums()` inside `score_policy()` anchors on `base_cal$R0`, `b0`, `phi_base`.
- Verified also: `cm_availability()` forcing has no eligibility check (`04_utility.R:166-172`).
