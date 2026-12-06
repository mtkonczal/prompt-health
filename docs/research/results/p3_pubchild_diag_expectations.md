# Pub-child diagnostic: expectations, written before any decomposition (2026-11-28)

Branch `p3-pubchild-diag`. ANALYSIS ONLY, no model code. Object: the existing family-glitch run in
`choice_model/output/s15_t7c_decomp_fwd.rds` (t7c "fwd": glitch-calibrated families, mode 1, static, families only, fix as policy),
where the Medicaid gain is +0.471M against CBO 58313's +0.1M. Overshoot used below: 0.471 - 0.1 = **0.37M**. The pub-child Option A
in `p3_pubchild_design.md` is not approved; this diagnostic decides which mechanisms are real before any option is chosen.

**Disclosure of what I had seen before writing this.** I listed the `.rds` structure (tables `mem` 73,005 x 29, `hiu` 25,956 x 43,
`alt` 26 x 4 and their column names) and printed the `alt` table, which is the aggregate shift by alternative of the HIU-weighted
probability mass (`dW`, weights W / n_mod): S1 -448k, ECD1 -198k, EF1 -197k, SPO1 -129k, UN -101k, PUB -26k, oB -20k, SM1B +958k,
SM1S +81k, SM1G +79k, mB +4k. I had NOT computed any Medicaid number from these tables. So the predictions on *which alternatives the
families leave* are informed by that table and are not blind; the Medicaid attributions, the dual shares and the base EF1/EPO1
probabilities below are blind. What the `.rds` lacks for (a) and (c) (HIU x alternative probabilities) is raised with the reviewer first.

## What the model does (code read, not run)

- Type labels (08:63-67): `fm_member_type()` counts cover code `D` (child on the employer plan with Medicaid secondary, alternative
  ECD) as plan type **ESI** (`cover %in% c("F","S","D")`), 100% ESI and 0% MCD. `fm_alpha()` (08:262-295) allots a `D` member 0.5 to the
  employer nest and 0.5 to the public nest. So a dual-covered child is "an ESI person" in the type counts (shifters, enrollment, targets)
  and "half Medicaid" in the GNL nest shares.
- Prices (08:131, 135): `EF1 = cf(n_mod) (1 - mtr1)` and `EPO1 = cf(n_off) (1 - mtr1)` with `cf(n) = family contribution if n >= 2 else
  single`. For two-parent HIUs `n_off >= 2` so EF1 and EPO1 cost the same flat $7,260 x (1 - mtr). EPO1 differs only through out-of-pocket
  (the pub children leave the plan's spending pool and sit on Medicaid at 2%) and through the shifters (children count MCD, not ESI).
- Under every marketplace, SMk, PUB and SPO alternative, pub children are `M` (type MCD); under S* they are `U`.

## Definitions fixed in advance

- Medicaid change of a member = (s_MCD - b_MCD) from the member table, times person weight; sums to the +0.471M (to be checked).
- Source alternative of a Medicaid gain (needs the probability matrices): within each HIU, probability mass that leaves alternatives
  (dP < 0) is allocated pro rata to the alternatives that gain mass (dP > 0); the Medicaid gain of a flow from i to j is
  `N_MCD(j) - N_MCD(i)` (member counts under the alternatives) x flow. Report by source alternative group: EF1/EF2, ECD1/ECD2,
  EPO1/EPO2, S1/S2/S12, SPO*, PUB, UN, oB/oS/oG, mB/mS/mG.
- **Type-count artifact** = the Medicaid gain that disappears if `D` children are counted as MCD instead of ESI (variant 1), and the
  gain if `D` is split 50/50 as in `fm_alpha` (variant 2). A gain from leaving ECD is a pure accounting move if the `D` child was
  already enrolled in Medicaid in reality.
- Duals = pub members with `cov_esi_adj == 1` and `cov_medicaid_adj == 1`. The "observed ESI" group of t7c = `obs_type == "ESI"`
  (employer has priority), which contains duals.
- Share of the overshoot explained = (amount removed from the Medicaid gain) / 0.37M. Mechanisms overlap (the artifact and the duals
  are largely the same children), so shares are NOT to be added; the report states the overlap.

## Predictions

**(a) By source alternative.**
- 85-95% of the +0.47M comes from three sources: S1/SPO1 (self-only worker, family uninsured or on Medicaid, moving to SM1: pub
  children go U to M, a real uninsured-to-Medicaid move, not an ESI exit), EF1 and ECD1. Rough split: S1/SPO1 35-50%, EF1 20-30%,
  ECD1 20-30%. EF2, EPO*, PUB, oX and mX sources each under 5%.
- The type-count artifact (ECD leavers counted ESI to MCD) removes **0.08-0.20M** of the gain under variant 1 (22-54% of the
  overshoot); variant 2 about half of that. This is the largest single piece I expect.

**(b) Duals.**
- Duals are 30-60% of the 0.61M observed-ESI pub group (0.18-0.37M). They carry a disproportionate share of that group's +0.17M gain,
  50-70%, because ECD (type ESI for a dual child) is the alternative they sit in, and leaving it is the artifact in (a). So (b) is mostly
  the same mass as the artifact in (a), not an additional piece (overlap 70-100%).

**(c) Base EF1 vs EPO1 in two-parent HIUs with a pub child and offer 1 (EPO1 needs `split_ok`).**
- Price is identical, EPO1's out-of-pocket is lower (children's spending leaves the plan), so on cost EPO1 dominates; but the shifters
  (cell deltas, children counted ESI under EF1, MCD under EPO1) were calibrated to the observed counts, which have 0.61M pub members on ESI
  against 0.82M on Medicaid. Prediction: HIU-weighted base probabilities in this group of **EF1 25-35%, ECD1 25-35%, EPO1 10-25%**: kids
  on the employer plan (EF1 + ECD1) at least twice EPO1. If instead EPO1 is the largest, the identical pricing is doing real work and
  EF1 is a thin alternative, which would make the Medicaid gain come from EPO-like mass already counted MCD in the base.
- Share of the overshoot "explained" by the pricing tie: descriptive only (no counterfactual is run here); I expect it to be small
  (under 15%): the tie matters for the base mix, not for the policy response.

**Combined.** Artifact plus duals (one overlapping mass) 30-55% of the 0.37M overshoot; S1/SPO1 uninsured-to-Medicaid moves are NOT an
artifact and stay; the remainder is the +0.25M observed-on-Medicaid part, which no mapping change reaches (t7c). I expect the
diagnostic to leave **at least 0.15M of the overshoot unexplained**.

## What would change my view

- Type-count artifact under 0.03M: the `D` counting is not material; the Medicaid jump is the take-up-by-flag mechanism of the design note.
- Duals under 15% of the observed-ESI group: the 0.61M is mostly ESI-only children, and Option A's `pi` would address more than I expect.
- EPO1 at 40% or more of the group: the base already puts many pub children on Medicaid with the parents on ESI, and the Medicaid gain
  comes from the marketplace side, not from EF1/ECD1 exits.
