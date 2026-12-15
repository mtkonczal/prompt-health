# Opus 5.5 referee report (2026-12-14)

Referee report: age-specific β in PROMPT. I read the files, git history, Tebaldi PDF pp. 592–599 and 603–604, and the hisim_py spec. I ran nothing and edited nothing.

**Facts checked.** The Tebaldi citations hold: α_t(z) is on p. 598; the seven bins and 644 parameters are on p. 599; Table 3, including 44–49 (−5.69, SE 0.136) and 50–55 (−4.86, SE 0.108), is on p. 603. The trace ratios also hold (`tier1_trace.csv`): young-to-old is 1.46 at β=35 and 1.42 at 58.5, against Tebaldi's 2.05. Two small errors:
- The brief cites R0 against CMS 0.87, but `tier1_target_spec.csv` uses 0.8420. `v021_decisions.md:26` says 0.870 "on PROMPT's claims basis", so the two files disagree.
- hisim_py's ">55: 3.0–3.7%" (spec line 415) leaves out Tebaldi's 56–61 value of 3.83.

**(a) Partly.** Under θ=0, one β cannot produce the gradient. The rebaselining memo (01384a3^, lines 76–81) expected log utility plus OOP risk to produce the gradient with no free parameter, and that expectation failed. The weakening is real and documented: 537f17b made the gate a pooled ±1 pp band, about five times the bin SEs, and a sign test. But "the cause is inherited structure" is premature. The experiment's weights include unsubsidized and family members (`tier1_household.R:24-31`). Unsubsidized older enrollees pay high premiums, which lowers consumption c and raises E[1/c], so they inflate the old-age response. Step 1 must measure that first.

**(b) Partly.** Literature inputs can be matched by construction. The SEs (0.08–0.22 pp) are tiny next to the transport error from California 2014–17, a mandate era, and a quasi-linear model. The tests should be held-out moments:
- Tebaldi's Table 3 Silver-elasticity row, which is not fit. Its young/old ratio is 1.58, and a whole-index β(age) produces a within-nest gradient.
- Saltzman's age elasticities (18–34 vs 55+, ratio about 2; hisim spec line 416).
- 2025→26 Marketplace change by age from the CMS OEP PUFs, preregistered before anyone looks at it.
- Tier 2, the Medicare buy-in, and 2027.

**(c) Agree.** hisim_py is the current approach: one β₁ (spec line 292), age entering only δ(y,a,e), five free parameters (line 404), coarse Tebaldi (415), and "never… add parameters" (427). It is not equivalent to the proposal.

**(d) Agree it comes first; the spec needs fixes.**
- Tebaldi excludes dependents up to age 25 (p. 594) as well as households with children (p. 593).
- Define "subsidized" as computed benchmark PTC > 0, a person attribute, not PTC on the chosen plan.
- California expanded Medicaid, so subsidized enrollees there are 138–400% FPL (mean 214%, Table 2). Drop the 100–138% subsidized people in non-expansion states, or report them separately.
- The 2026 current-law base, with the original applicable percentages and the 400% cliff, matches 2014–17 better than 2025 does. Keep it. The missing mandate penalty in 2026 changes baseline take-up q.
- Preregister what is transported: the semi-elasticity, which is the brief's choice, or the (1−q)-adjusted α. Take-up differs (Tebaldi 0.22–0.38, p. 596).

**(e) Disagree with seven free step bins.** Shifter age cells are only ≤30, 31–50 and 51+, crossed with FPL (`03_singles_data.R:174`; families use head age, `07_family_data.R:124`), with shrinkage for small cells (`05_calibrate.R:23-48`).
- Tebaldi bins 26–31 and 50–55 straddle cell edges, and 31–50 holds about 3.5 bins. Baseline shares at bin resolution are therefore not pinned. They move with each β_k, so the Jacobian is not near-diagonal and the fine-age baseline profile drifts unchecked.
- Step bins also create jumps in counterfactuals at ages 31/32, 49/50 and so on. Those matter for buy-in age cutoffs.
- A two-parameter log-linear form likely misfits. Rough inversion of the five current bins gives β/58.5 ≈ 1.28, 1.28, 1.17, 0.95, 0.82: flat to about 40, then falling. That is roughly 0.5 pp off at some bins, outside the SEs.
- **Recommend:** seven knots at bin midpoints, piecewise-linear in age, flat outside 28.5–63. This is still exactly identified and continuous. Cut shifter age cells at Tebaldi's edges, add a monotonicity check, and preregister a fallback.

**(f) Partly.** Use the adult-weighted mean of β, children excluded. The oldest-adult rule is discontinuous and tilts toward the old; run it as a sensitivity. Tebaldi gives no information on families with children (p. 593), so label every family β as an assumption.

**(g) Disagree with silent demotion.** β=58.5 is set by CommCare at its band edge (−27.00, R1). That band is ±1.5 pp around an SE of 7.4 (`tier1_target_spec.csv`). Keep CommCare in a joint minimum-distance fit at its true SE. Tebaldi then dominates, but the RD-versus-structural tension is recorded and not decreed away. Whichever is chosen, fix it before any run, because the choice moves Tier 2.

**(h) Partly.**
- AFG slopes are fit to Tier-1 literature targets, so a conditional refit (as D82a allowed) does not breach the firewall. β(age) does change workers' compensating variation by age, and three size slopes cannot absorb that. Report ESI offer rates by firm age mix.
- Expect Tier 2 expiration to worsen: pooled elasticity rises and the model is already −26% against a −22 to −10 band (`tier2_real_world_scorecard_v021.csv`). Preregister that direction.
- Medicare buy-in: the v0.2.4 grade stays the record; a rerun is post-hoc only.
- 2027: precedent labels post-freeze forecasts `_ungraded` (`prospective_2027_v021_ungraded.csv`), and `_addendum1` is the graded record. Do the same for v0.2.5. The "before 2027 data arrive" claim is shaky: 2027 OEP snapshots are likely already public (I did not check). Log the information set.
- Calling this "v0.2.5" is fine only with a new config SHA and all L results kept as graded.

**(i) Missing items.**
- Inertia (p. 604): the gradient may be partly churn, so be careful on permanent policies.
- The Silver-row test from (b).
- Family charges in the current design include children.
- A skeptic attacks first: six added parameters to hit seven numbers after Tier 2 was seen, and dropping a quasi-experimental estimate (FHS) for a structural one. Every free choice must be preregistered before the restricted-estimand run results shape it: functional form, family rule, ages 19–25, CommCare role, transport form.

**Verdict:** Proceed with changes:
1. Run the corrected estimand first, with dependents excluded, PTC defined at the benchmark and the expansion-like FPL range.
2. Use continuous piecewise-linear β(age) with shifter cells cut at Tebaldi's edges.
3. Keep CommCare in the fit at its true SE.
4. Add the held-out Silver, Saltzman and 2026-by-age tests.
5. Label the v0.2.5 2027 forecasts ungraded and log the information set.
6. Preregister every remaining choice and the expected direction of Tier 2.
