# Phase C1 feasibility (Programmer, 2026-12-06; no runs)

## (1) A1 "credit held": feasible as an analysis-side override, no model code
Mechanics:
- Family credit is `ptc_amount(elig, fpl_proj, magi_proj, b21 x fS x rate_elig, 1, sched)` = max(0, bench - ap(fpl_proj)/100 x magi_proj) (08_family_utility.R:122; 01_plan_design.R:116).
- When children move to Medicaid, `rate_elig` (the eligible coverage family's rate) falls, so bench falls while the contribution ap x magi does not.

Proposed implementation:
- A1 contribution = ap x magi x r, with r = rate_elig_scen / rate_elig_base (= adults-only bench / base family bench).
- Wrap `build_scenario_state()` in the analysis script, as the eo_wtp recorder did. Call the original, then, for HIUs whose `rate_elig` differs from the base (matched by `hiu_id`, 0 < r < 1), set `hiu$magi_proj <- magi_proj x r` in the scenario state.
- Every downstream user then sees one consistent credit: the m* credit and the SM* split-plan credits inside fm_premiums (08:122, :158), and the ledger / full-PTC SM recomputations (18_ledger.R:107, 14_ptc_full.R:39), which read the same `hu`.
- magi_proj has no other scenario-time use. ESI affordability (07_family_data.R:155) is computed when the state is built, before the override. The k-variant family table (children's own plan, 21_kids_family_alt.R) is built inside the state, so it keeps the unscaled MAGI, which is correct (not parents' coverage).

Flags:
- SM* (taker on ESI plus others on the marketplace) credits are scaled by the main `rate_elig` ratio, not by their own `rate_elig_xk` ratio: an approximation. The alternative (wrapping fm_premiums plus the two ledger lines) is messier. Proposed: report the SM share of affected HIUs.
- A1 is a counterfactual contribution rule, not law. HIUs with no remaining eligible member (r = 0) are left alone (credit 0 either way).

Verification ("reproduces A0 where no child moves"):
- (a) Wrapped vs unwrapped scenario state: every table identical except `hiu$magi_proj` on the changed set.
- (b) fm_premiums at the same factor on both states: rows of unchanged HIUs identical (C, ptc, all columns).
- (c) Changed HIUs: ptc equals the hand formula max(0, bench_s - ap x magi x r) to 1e-9.

Outcomes then differ everywhere through the premium loop, as intended. "Exact" applies at the premium function, not at final coverage.

## (2) A3 premium_loop = "fixed": exists
16_scenario.R:485, :504: "fixed" uses the base factors (factor 1, factors_base).

## (3) A4 mk_family_alt = FALSE, offers none vs perm: works under d72
- score_policy refuses only mk_family_alt with offers (16:497).
- Phase B already ran exactly this pair under s14 ("PhaseB_perm_offers": mk_family_alt FALSE, offers perm, ecd target, EE+1). Its CSV row gives an s14 reproduction target for the perm half (the none half has no saved row).
- d72 has offer_two_way FALSE, so no conflict. The member tau path covers offers (Step 2c E1, refit).

## (4) Reads R1-R3: available from the headline state (score_policy include = c("state", "eval")), with two definitional flags
- **R1 (flows):** the model is probabilistic. "Adults who become UN" is the change in member P(UN) (ledger_member_prob on base vs scenario fP / fk), decomposed by HIU attributes:
  - base MKT / OFF mass of the same adults (prior state as probability mass, not individual transitions);
  - FPL band;
  - nongroup N (tcN);
  - children's destination (their dMCD vs d dual);
  - base vs scenario fp$ptc > 0.
  Wording suggestion: "probability-mass decomposition", not "flows of individuals".
- **R2 (choice-set audit):** recompute the scenario fp, A and V (as eo_f_eval does) for the HIUs with adult dUN > 0. With the children `pub`, the m* / o* alternatives ARE "parents nongroup + children Medicaid" (fm_member_cover). Report their availability, and V(m*) vs V(UN) and V(PUB). The k-variant composite (fk) is also available for the mk_family_alt check.
- **R3 (standalone valuation):** "base-state WTP for adult-only coverage" does not exist. In the base the children are not pub, so there is no adults-only alternative; every family nongroup alternative covers the children.
  - Proposal: measure in the SCENARIO state: gross WTP = V(best m* / o*) + C(m*) - V(UN), in dollars (2019 form, linear), against the net premium C(m*).
  - Or use the scenario state at base premiums (A3) to separate the premium.
  - Please reword R3.

## (5) v5_notrim seed rebuild: feasible, low risk; do NOT run build_v5.R
- build_v5.R would rewrite v5, v5_notrim, the v5 seeds, the wealth file and results/step2_v5_p4_2026-12/. Instead, a scratch builder `base_file/build_v5_notrim_seeds.R` (new, analysis-only) that copies build_v5.R steps 1-2 (code_coverage(cbo_ihs_insured = TRUE), reweight_to_cbo(stage2_ss_area = FALSE)) and `build_one_seed(p, seed, oep_target = NA)` for seeds 20260507-09.
- Writes `asec2026_persons_v5_notrim_s507.rds` (s508, s509; gitignored).
- **Check first:** seed 20260506 rebuilt must be `identical()` to the saved v5_notrim (stop otherwise).
- **Protected files:** it sources base_file/R/*.R (06_taxes_eligibility.R and 06b_pe_cache.R are only defined, never called). Input is v2, which already carries the PolicyEngine outputs. adjust_medicaid / adjust_marketplace make no tax calls, so the PE cache is untouched and no file under base_file/R changes.
- **Runtime:** about 2-3 min per seed (Step 2b's marketplace-only rebuilds took 44 s for three), about 10 min total including the identity check.
- Not needed: wealth files (un_wealth is FALSE in d72 and s14).

## (6) Target-vintage arm: feasible, but the R0 target needs a clarification
- Under the Phase B settings (esi_ee1_tier, ecd target) R0 is not 1.035 even in the main specs: Step 2c MK base R0 was 1.0236 (s14) and 1.0344 (member, old parameters).
- The D72 fit defines theta on the PLAIN d72 calibration (v4, no Phase B switches). Proposal: re-solve theta at beta 1.05e-3 on the plain d72 calibration to R0 = 1.035 (the fit's secant, about 3 calibrations), then run the Phase B headline with (beta 1.05e-3, that theta). Please state this in 5b.
- kappa does not enter (offers off) ✓.

## (7) Runtime (one R process)
| Block | Min |
|---|---:|
| Seed rebuild (3 seeds + identity) | ~10 |
| A0 v4 d72 + s14 (s14 repro, 36 cols) | ~3 |
| A1 (d72, s14; reuse calibration, plus checks a-c) | ~2 |
| A3 (d72, s14) | ~1.5 |
| A4 pairs (d72, s14; none + perm; s14 perm repro) | ~4 |
| Reads R1-R3 (d72, from the A0 state) | ~2 |
| Item 3: v5_notrim d72 + s14; 3 seeds d72 | ~8 |
| Target vintage (theta solve ~3 calibrations + 1 run) | ~4.5 |
| **Total** | **~35-40** |

## Other flags on the draft
- **Section 4, channel 2 residual:** L - (A1 + A3 + R2 bound) mixes arm effects (non-additive; each arm changes the premium loop) with a bound. Suggest defining each arm's effect as L - L_arm, and reporting the residual and the interaction (A1 and A3 jointly, one more score, about 0.5 min) so non-additivity is visible.
- **Section 5 contrast** "d72 vs s14 (v4): adult 19+ UN = L - 0.27": fine, but the s14 adult number is 0.2665 (CSV).
- **Section 4 A0:** the s14 repro of PhaseB_main_dual25 is available (36 cols, 1e-6; Step 2c did it). The d72 A0 has no prior row (new).
- **Seed SD:** with the default plus 3 seeds, the SD is on 4 draws. Report it as such.
- **A4:** the "do not compare against the headline" note is right (mk_family_alt differs).
