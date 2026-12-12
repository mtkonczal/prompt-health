# D86 family Medicaid/CHIP fix: design note

December 11, 2026. Approved by the owner as recommended (D87): both changes in order with the stop rule, Change 2 scoped to children under 19, flags default TRUE in `d72` and `p4`. Serves roadmap Step 2 (D86). Nothing here changes L's config file, its hash, θ, κ, μ or β.

## The problem

Under enhanced-credit expiration (Backcast 1 setup, 2025 base), family Medicaid/CHIP mass falls 0.42M, mostly at 100–200% FPL ([memo](../results/expiration_mechanisms_2026-12-11.md)). Families that leave a Marketplace alternative, where public-eligible members are on Medicaid, partly land on `UN`, which puts every member uninsured (`choice_model/R/08_family_utility.R:50`). A parent dropping a subsidized plan takes an enrolled child off CHIP, and the modeled rise in the uninsured is inflated by the same amount.

Two things make this harder than deleting `UN`. Eligible-but-uninsured children exist, and the base needs them. And `PUB` has always been available to these families, so the flow to `UN` partly reflects calibrated shifters. Those shifters were fit to a 2025 base in which 0.83M public-eligible Marketplace reporters were matched to `UN` by a zero-score tie ([memo](../results/base_composition_diagnostic_2026-12-11.md)). The tie may be part of the cause.

## The fix: two changes, applied in order

**Change 1. Second match score for exact ties (`fam_obs_tie2`).** In `fm_observed_alt()` (`choice_model/R/09_family_calibrate.R:33`), alternatives exactly tied on the current type score are ranked by a second score. It is the full match score with two added equivalences: a public-eligible member observed with nongroup coverage matches Medicaid, and observed Marketplace and off-exchange match each other. Tie-breaks run in this order: type score, second score, the existing `obs_dual` score (`:41-48`, with its tie set recomputed after the second score), then order in `fm_alts`. Non-tied matches and `matched_share` do not change.

- It covers all three known cases. The 0.83M all-public-eligible HIUs in 2025 go to `PUB`. The 0.056M public-eligible reporters in mixed HIUs tied between `UN` and `PUB` go to `PUB`. The 0.025M lawful off-exchange reporters in 2026, whose off-exchange alternatives off-exchange dominance removed, go to a Marketplace alternative rather than `EF1`, because `EF1` scores zero on their members under the second score. That is what the comment at `08_family_utility.R:270-273` already says happens.
- **This changes empirical meaning.** In the 2025 base, family Medicaid targets rise about 0.88M and family uninsured targets fall by the same amount, so Backcast 1 and 2 baseline levels change, not only the expiration response. In 2026 the shift is about 0.04M.
- It differs from the pruned `fam_mcd_keep` switch (`00_params.R:32`; [t8c report](../session15/session15c_t8c_report.md)), which relabeled members' observed types and never converged. Change 1 leaves observed types alone and only changes which alternative an HIU is matched to, so the calibration targets stay counts under an available alternative and remain reachable. Convergence is still tested.
- I rejected rescoring every HIU the way the 2026 build's Medicaid adjustment does, because that changes matches outside the ties.

**Change 2. Enrolled children stay enrolled (`fam_pub_dominance`), only if needed.** For an HIU whose base observed alternative puts a public-eligible child under 19 on Medicaid (cover `M` or `D`), remove `UN` from its choice set. `PUB` gives the same private coverage at zero premium and keeps those members on Medicaid. The gate is computed once from the base observed alternative and base eligibility, carried on the scenario state, and combined with current eligibility, so a child who loses eligibility gets `UN` back. HIUs observed on `UN` keep it, so eligible-but-uninsured children stay in the base and in every scenario, and those families can still buy a Marketplace plan and bring children onto Medicaid. Newly eligible children (MediKids, public option) are not gated.

- **Why it is defensible.** Medicaid and CHIP are free or nearly free and are administered apart from the Marketplace. Since January 2024 states must give children 12 months of continuous eligibility (Consolidated Appropriations Act, 2023, sec. 5112), so a parent's Marketplace decision does not disenroll a child within the year. Enrollment is sticky; entry stays open. This is the narrowest form of state dependence in children's Medicaid status that addresses the artifact.
- **Scope.** Children only, because that is where the institutional case holds. Adult expansion enrollees churn for real reasons. Adults still count toward the closing criterion, so if they carry more than 0.05M of the remaining fall, I stop and bring it to you rather than widen the rule.
- **Self-only alternatives.** `S1/S2/S12` also leave public-eligible non-takers uninsured. Removing them where the matching `SPOk` is available would change the pooled employer-nest allocation in `fm_alpha()` for every HIU. I add that piece only if eligible members' `UN` mass through those alternatives rises by more than 0.01M.
- **Where it goes.** Not in `fm_availability()`. That function also builds the matching set (`10_premium_loop.R:91`) and the scenario check of whether the observed alternative is still reachable (`16_scenario.R:420`); the rule there would drop observed `UN` in every scenario and break the no-change identity. It also must not copy `off_dominance`, which is reapplied after forcing and overrides the observed choice. Instead, one function, `fm_avail_forced()`, does availability, forcing, off-exchange dominance and this rule, and replaces the code after each forcing line: `10_premium_loop.R:91` and `:116` (before `p5_k_compose` reads it), `11_employer_offers.R:121`, `16_scenario.R:426` (only under `alpha_rule == "scenario"`), `21_nondep_par.R:35`, `26_medicare_buyin.R:360`, `28_public_option.R:205`. Left alone: `16_scenario.R:209` (forced counts, reporting only) and `21_kids_family_alt.R:57` (no `UN` column).

**Order and stop rule.** Implement Change 1 and rerun the expiration case. If it meets the closing criterion, stop; Change 2 is not adopted. Otherwise add Change 2 and rerun. Per D86, the tie confirmation is time-boxed to one day.

**Flags.** Both default TRUE in presets `d72` and `p4`, FALSE in the frozen `s14`, `p4s14` and `p2`, each with an environment switch, and both go in `new_fields` in `test_params.R`. L's config inherits them from `d72`, so its file and hash are untouched; Step 3 records the post-fix commit as L's model version, as D86 provides. Defaulting FALSE would require editing L's locked config.

## The test

1. **Unit tests** (new `choice_model/tests/test_fam_pub_fix.R`, added to `run_gates.sh`), on synthetic HIUs:
   - an all-public-eligible HIU of nongroup reporters matches `PUB`; the 2026 off-exchange case matches a Marketplace alternative even with an offer; a non-tied HIU's match is unchanged; the second score composes correctly with `obs_dual`;
   - an HIU observed on `UN` with a public-eligible child keeps `UN` in the base and in a scenario built by `16_scenario.R`;
   - an HIU observed on `mB` with an enrolled child loses `UN`, and under a Marketplace price rise it still puts zero probability on `UN`;
   - a newly eligible child keeps `UN`; a child who loses eligibility gets `UN` back;
   - the matching set and the scenario reachability check are unchanged by Change 2;
   - a no-change scenario built by `16_scenario.R`, including an observed-`UN` HIU with a public-eligible child, reproduces base probabilities to 1e-12, and total persons are conserved;
   - a scan that every `fm_force_index(` call outside the two reporting sites goes through `fm_avail_forced()`;
   - calibration converges with both flags on, with iterations and maximum error reported.
2. **Flag-off identity.** With both flags FALSE, results reproduce the current code bit for bit.
3. **All gates**, with the exit status and every line of `gate_logs/rc.txt` checked.
4. **Expiration case** for each flag setting run (Change 1 alone; both, if Change 2 is needed). Report net changes in public-eligible family members' expected mass by type (Medicaid, employer, Marketplace, uninsured) and by alternative group, by age under 19 or not. The model gives expected mass in each state, not member transitions, so the report is in net changes.
5. **Side by side**, old and new, re-reported but not regraded: Backcast 1 (individual market, Marketplace, Marketplace above 400% FPL, family Marketplace change, baseline and change in uninsured and Medicaid), Backcast 2, and the rows of the [Tier 2 comparisons memo](../results/phase3_tier2_comparisons_2026-12-11.md) and [validation scorecard](../../../validation_scorecard.html) that move. The D81 2027 forecasts came from pre-fix L and stay graded as frozen, so the released L is not itself graded on them; I'd report post-fix 2027 numbers beside them, ungraded.
6. **Tier 1** moments on the fixed code, 2026 base, β fixed at 58.62. If any Tier 1 gate fails, I stop and bring it to you; no refit.

**Closing criterion, defined.** On the 2025 base in the Backcast 1 setup, premiums re-solved, with the final flags: the net change in expected family Medicaid/CHIP mass among members flagged `medicaid_chip_elig_hisim`, all ages, post-fix expiration minus post-fix base, is no smaller than −0.05M. The rules-eligible figure and the change in the same members' uninsured mass are reported beside it, so a Marketplace inflow can't hide a fall in Medicaid. The 0.42M benchmark itself moves once Change 1 changes the base; both are reported.

**Closes when** gates pass, the side-by-side table is written, and the criterion above is met.

## What changes downstream

The Medicaid shifter feeds other modules, so their scores move: MediKids donor cells (`16_scenario.R:405-415`, `donor_cell` and `anchored_decay`), the MediKids family variant (`21_kids_family_alt.R:47`) and the public option. None has a reported v0.2 score yet, so nothing graded is lost, but Phase 4 scores start from the fixed code.

## What I expect

These are expectations, not results. Change 1 shrinks the 0.42M fall, perhaps by half or more, because the Medicaid shifter in the affected cells stops being fit to misassigned members. Any remaining fall runs from `mB` to `UN` and is mostly children, which Change 2 removes. The modeled uninsured increase under expiration falls by about as much as the Medicaid fall shrinks. Family Marketplace exits may fall slightly, since the outside option for these families becomes `PUB`; I don't expect any graded Backcast 1 verdict to change. Tier 1 runs on the 2026 base, where the tie moves about 0.04M (base composition memo), so I expect it to stay within its gates.

## Decisions for the owner

1. Approve the two-change design with its stop rule.
2. Scope of Change 2: children under 19 (recommended) or all public-eligible members.
3. Flags default TRUE in `d72` and `p4`, leaving L's config file and hash untouched (recommended), or default FALSE with a ruling to edit L's config.

Design debated with an Opus peer reviewer, who found the placement leaks (`16_scenario.R:420`, the `off_dominance` pattern), proposed the second-score tie fix and the stop rule, and reviewed this draft. I checked the cited lines; nothing has been run.

## Addendum, December 12, 2026: implementation results (closing criterion not met; owner ruling needed)

Script `choice_model/validation_v2/11_d87_family_medicaid_check.R`; outputs in `choice_model/output/d87_check/` (gitignored). 2025 base, Backcast 1 setup, premiums re-solved. Millions of persons.

| Setting | Eligible members' family Medicaid change | Uninsured | Employer | Ind. market | Marketplace | Above 400% |
|---|---|---|---|---|---|---|
| Flags off (graded record) | −0.415 | +0.338 | +0.078 | −26.5% | −28.1% | −31.4% |
| Change 1 | −0.321 | +0.242 | +0.078 | −26.5% | −28.1% | −31.4% |
| Changes 1 and 2 | −0.175 | +0.095 | +0.080 | −26.5% | −28.2% | −31.4% |

Children carry 99% of the change in every setting. Change 1 moves the 2025 family targets from uninsured (15.21 to 14.31) to Medicaid (35.61 to 36.65), with Marketplace (8.893) and off-exchange (0.672) unchanged.

**Two corrections made during implementation.** (1) The first version of the second score matched observed Marketplace and off-exchange both ways. That flipped old `mB`/`oB` ties in mixed-status HIUs and moved 0.077M of the Marketplace target to off-exchange; the peer reviewer traced it. The match is now one-way (observed off-exchange counts as Marketplace), and the targets return exactly. (2) The self-only piece of Change 2 was triggered: with `UN` removed, eligible members' mass on `S1/S2/S12` rose 0.028M, above the 0.01M trigger. Its decision was made by the design's own rule.

**Code review of the final implementation (peer reviewer).** Two leaks found and fixed: projections built their family state without the gate, so years after 2026 ran without Change 2 (`13_projection.R`); and the Medicare buy-in composite rebuilt `UN` and the self-only columns from an ungated availability (`26_medicare_buyin.R`). Neither touches the Backcast 1 numbers above, which use neither path. Scan tests now check that every family-state constructor carries the gate and that the buy-in composite re-applies it. A new real-data test (`test_fam_pub_scenario.R`) confirms that in a structural scenario untouched families get exactly the base probabilities, including 515 families observed uninsured with an eligible member, who keep `UN`. Two notes on the record: the D88 measure is zero by construction (in a gated family every remaining alternative puts eligible members on Medicaid or a private plan, since a child is never an offer holder), so it confirms the implementation rather than behavior; and an intermediate run (−0.182M, before the self-only piece) also used the two-way match and is not reproducible at the final code, so it is not reported.

**Where the remaining −0.175M sits.** Net changes, by the HIU's observed alternative:
- Gated families (an enrolled child): −0.047M, all to employer coverage. Uninsured change 0.000M.
- Ungated families observed uninsured: −0.077M, to uninsured. Their base Medicaid mass is model probability on Marketplace alternatives, not observed enrollment, so continuous eligibility does not apply. This is a modeled welcome-mat effect run in reverse, with no estimate in the literature that we know of to anchor its size.
- Ungated families with eligible children observed on the employer plan: −0.045M (uninsured +0.018M, employer +0.027M).
- Other: −0.006M.

**Why the criterion can't be met under this design.** Movement to employer coverage alone is 0.080M, above the 0.05M bar, and was present before any fix. The bar assumed all of the 0.42M was the `UN` artifact. Widening the gate to observed-uninsured families would delete their observed alternative, making their targets unreachable and erasing eligible-uninsured children, as `fam_mcd_keep` did.

**Recommendation (agreed with the peer reviewer; adopted by the owner as D88, December 12).** Amend the criterion to measure the artifact D86 targeted: under expiration, eligible members' uninsured mass within gated families rises by no more than 0.01M (now 0.000M). Report the total change with the decomposition above as modeled behavior, and state the welcome-mat effect as a limitation. Its mirror shows up in the extension score (about +0.17M children's Medicaid), so the extension debate's D28 expectations should name it, with a sensitivity that holds ungated families' predicted children's Medicaid at base.

## Addendum 2, December 12, 2026: gates and Tier 1 (Tier 1 stop; owner ruling needed)

**Gates.** All 41 pass on the final code. Two expectations in `test_scenario_state.R` moved and were updated with D87 notes: the d72 permanent-offers credit change (48.551B to 49.028B complete, 35.506B to 35.711B own-Marketplace), and the base nest-allocation check now rebuilds from the post-rule availability `A0` (identical to the old reference with the flag off).

**Tier 1 at L's locked values** (β 58.62, θ 0.025, κ and μ from `v02_literature.R`; `choice_model/validation_v2/12_d87_tier1_check.R`). The first run reported CommCare −28.43%, but the Tier 1 harness (`tier1_household.R`, `tier1_diagnostic_helpers.R`) built its own family availability without the Change 2 rule, so the price experiments brought `UN` back. The peer reviewer found it; both files now apply the rule, and the scan test covers `validation_v2/`. Corrected results:

| Moment | Band | Locked (flags off, reproduced exactly) | Change 1 only | Changes 1 and 2 |
|---|---|---|---|---|
| CommCare | −27 to −24 | −26.9998 | −26.965 (pass) | **−27.117 (fail by 0.12)** |
| Tebaldi overall | −6.68 to −4.68 | −5.000 | −4.987 | −5.020 |
| Age gradient | > 0 | 1.74 | 1.76 | 1.78 |
| Offer slopes | fit | exact | exact | within 0.0003 |

The locked fit sat at CommCare's edge (−26.9998), so any increase in the response of eligible adults below 200% FPL fails it. Change 2 removes `UN` for families with an enrolled child; parents in those families respond slightly more to a Marketplace price charge. The design's stop rule applies: no refit without an owner ruling.

**Recommendation (agreed with the peer reviewer).** Refit β only on the fixed code under the registered D82a procedure, with θ, κ and μ held at L's values, after committing a dated addendum to `docs/research/preregistrations/tier1_fit_decisions.md`. Expected: β falls slightly below 58.62, CommCare returns to the band near its edge, Tebaldi overall moves a little toward −5.0. Tier 1 moments are fitted, not held out, so D28 permits this. L gets a new config and hash. Report Backcast 1 and 2 in three columns: old L, fixed code at the old β, fixed code at the new β. The graded record and the frozen D81 forecasts stay with old L, and new L is not graded on them. Calibration A is then built on the fixed code. Rejected: dropping the self-only piece because it fails Tier 1 (choosing a specification by which version passes is a specification search), and shipping Change 1 only (it leaves a known −0.32M artifact to protect a lock D86 expected to move).

## Addendum 3, December 12, 2026: β-only refit under D89 (Tier 1 passes; new L)

The owner ruled (D89) to refit β only on the fixed code under D82a, holding θ, κ and μ at L's values. Registered in `e72b4b8` ([decisions](../preregistrations/tier1_fit_decisions.md#december-12-addendum-under-d89-β-only-refit-on-the-d87-code), [expectations](../preregistrations/tier1_fit_expectations.md#december-12-addendum-under-d89)) before any run. Script `choice_model/validation_v2/13_d89_beta_refit.R`; curated outputs in [`results/validation_v2/d89_refit/`](../../../results/validation_v2/d89_refit/).

**Fit.** The harness reproduced the Addendum 2 flags-on moments at the old β (largest difference 5×10⁻¹⁵). The registered search took 40 live evaluations and selected **β = 58.0942365471909** (old 58.6222265538123; registered expectation about 58.1, range 57.8 to 58.4). Local rank 4 of 4, condition number 3.58. Offer-block loss at the held slopes is 3.5×10⁻⁶.

| Tier 1 moment | Band | Old L | Fixed code, old β | Fixed code, new β |
|---|---|---|---|---|
| CommCare (%) | −27 to −24 | −26.9998 | −27.117 (fail) | **−26.9998** |
| Tebaldi overall (%) | −6.68 to −4.68 | −5.000 | −5.020 | −5.001 |
| Age gradient (pp) | > 0 | 1.738 | 1.780 | 1.776 |
| Offer, under 50 | −0.944 to −0.683 | −0.8133 | −0.8136 | −0.8135 |
| Offer, 50 to 499 | −0.363 to −0.161 | −0.2619 | −0.2620 | −0.2619 |
| Offer, 500+ | −0.215 to −0.030 | −0.1227 | −0.1227 | −0.1227 |
| R_base (diagnostic) | | 1.0468 | 1.0464 | 1.0464 |

As before, the fit sits on CommCare's −27 edge, because the household loss falls as β rises. The installed config reproduces the refit on every moment (`12_d87_tier1_check.R --installed-l`).

**New L.** `choice_model/config/v02_literature.R` differs from the `ccbdbc5` lock only in the two β values. SHA-256 `88c95418fc8a4ec4e2fa5999baaa5ccd718b096d35a2c4ab70893e6491c87935`.

**Backcasts, re-reported and not regraded.** Old L is the graded record (Addendum 1 files). A flags-off run on the current code reproduces it exactly. Percent change, 2025 base.

| Metric | Band | Old L | Fixed code, old β | Fixed code, new β |
|---|---|---|---|---|
| B1 individual market | −22 to −10 | −26.48 | −26.54 | −26.46 |
| B1 Marketplace | | −28.14 | −28.22 | −28.14 |
| B1 Marketplace above 400% FPL | −55 to −35 | −31.42 | −31.37 | −31.27 |
| B1 individual market above 400% FPL | | −27.03 | −26.99 | −26.90 |
| B2 gross silver premium | | +10.64 | +10.66 | +10.67 |
| B2 Marketplace 250–400% FPL | 8 to 14 | +52.35 | +51.86 | +51.70 |
| B2 bronze / silver / gold (pp) | | −13.72 / −14.15 / +27.87 | −13.72 / −14.13 / +27.85 | −13.68 / −14.11 / +27.78 |

Full tables: [`d89_backcast_1_three_columns.csv`](../../../results/validation_v2/d89_refit/d89_backcast_1_three_columns.csv), [`d89_backcast_2_three_columns.csv`](../../../results/validation_v2/d89_refit/d89_backcast_2_three_columns.csv). No band status would change.

**Against the registered expectation.** β, CommCare (−26.9998), Tebaldi (−5.001), the age gradient (1.776) and the offer moments landed inside their registered expectations. The backcast expectation missed on size: I expected responses to shrink by about 1% of their size from the fixed code at the old β (individual market near −26.3%). The β cut shrank Backcast 1 by 0.3% (−26.54 to −26.46); the net change from old L is 0.02 pp. The direction held: every Backcast 1 and 2 response shrank. The expectation assumed responses proportional to β (a 0.9% cut), but the registered CommCare slope already implied a 0.43% change, so the miss is an inconsistency in the expectation rather than a model surprise. The grid shows a large β-independent part of the response (CommCare −20.2% at β 35, −31.6% at β 85, about −12% extrapolated to β 0), giving an elasticity of the Tier 1 moments to β near 0.4 to 0.5. Its source (θ or other non-β utility terms) and Backcast 1's lower elasticity (about 0.33) are untested. No band verdict would change: individual market, above 400% and 250–400% all still miss.

**Other notes.** The search selected the feasible root-finding iterate (CommCare margin 0.0002 pp), not the root itself (just outside the band), the same rule D82a applied; the addendum did not state this. Offer moments moved less than 0.0003 at the held slopes, against SEs near 0.05. The Tebaldi 56–61 diagnostic moved into its band (−4.023 to −4.017 to −4.001), mostly from the fix.

**Records.** The graded Phase 3 record and the frozen D81 forecasts stay with old L; new L is not graded on them. Scripts that reproduce old L by its hash (`10_explore_theta_map.R`, the wave 2 provenance strings) now stop or describe old L; they run from `ccbdbc5`'s config.
