# Step 2b Results: Decomposing the OEP-Trim Effect (`A3` -> `A4`) (2026-12-06)

Pre-registration: [step2b_oep_trim_decomp_prereg.md](../preregistrations/step2b_oep_trim_decomp_prereg.md) (commit `3255f97`; addendum 1 `943d3fc`, restating the shifter threshold in dollars before any shifter read was seen). Builds: `choice_model/analysis/step2b_build_bases.R`. Runner: `choice_model/analysis/run_step2b_oep_trim_decomp.R` (9 arms, 935 s, exit 0). Curated outputs: `results/step2b_oep_trim_decomp_2026-12/`. Team: Conductor (lead), Programmer (all R runs), Reviewer (read-only healthcare microsimulation economist).

**Bottom line.** The OEP trim raises employer offer drops through **projected-income attribution, not cell reassignment**. The trim raises enrollees' projected income, which changes the credits (and, for a few, the plan options) assigned to the same observed enrollees. Calibration absorbs that into marketplace taste, raising the marketplace shifter in almost every cell. The end-of-cycle review (section 9) found the main amplifier: in the family model the shifter scales with the number of marketplace members while the tier constants (`tau`) enter once per household. For singles the shifter rise is offset by falling tier constants (net about -$14 per member, no excess); for families the net rise per member is about 3x the price change. ESI holders share those cell-level shifters. Their no-offer marketplace utility rises, their pooled welfare gain from ePTCs rises about 50% in every income band, and offer drops rise about 45% in every band. Switching calibration cells to annual income leaves 100% of the offers gap in place. Any rule that moves reported enrollee income upward does this; sending the trimmed mass to 150-250% FPL only shrinks it to about 40%. The `v5` gain in above-400% entrants toward CBO's `3.5M` is withdrawn: it is ESI holders inheriting taste inferred from reallocated enrollees, not evidence about who enters at 400%+.

## 1. Reproduction and builds

- `A3` and `A4` reproduce the Step 2 scorecard (max absolute difference `4e-12`).
- The trim changes Step A as well as Step B: 41 sample persons (`0.10M` weighted) carry a different marketplace label in `v5` vs. `v5_notrim`, and `fpl_proj_mkt` changes for `15.43M` of enrollees. A literal `pid` swap would not have been exact, so both hybrids were built from a split copy of `adjust_marketplace()`. That copy reproduces `v5_notrim` and `v5` exactly (`identical()` on all 258 columns), as does the new `oep_trim_realloc` default.
- Enrollee shares by projected FPL (below 100 / 100-150 / 150-250 / 250-400 / 400+): `v5_notrim` 1.3 / 43.8 / 28.9 / 15.9 / 10.1; `v5` 1.7 / 29.7 / 36.7 / 19.7 / 12.2; `v5_trim150250` 1.3 / 28.4 / 44.3 / 15.9 / 10.1.

## 2. Gap table (later arm minus earlier arm; permanent ePTC, CY2026, `p4`)

| Pair | Offers lost | 400%+ entrants | <400% entrants | dESI | dUN | dPTC | Net federal |
|---|---:|---:|---:|---:|---:|---:|---:|
| `A3 -> A4` (the gap) | +1.27M | +0.73M | +0.71M | -1.36M | -0.18M | +$8.19B | +$5.11B |
| `D1 -> D2` (`kappa = 0`) | 0 | +0.31M (42%) | +0.39M | -0.18M | -0.50M | +$3.66B (45%) | +$3.28B |
| `D3 -> D4` (annual-income cells) | +1.27M (100%) | +0.76M (104%) | +0.60M | -1.43M | -0.09M | +$5.61B (69%) | +$2.16B |
| `A3 -> D5a` (trimmed Step B only) | +1.23M (97%) | +0.70M (96%) | +0.71M | -1.32M | -0.19M | +$8.10B (99%) | +$5.15B |
| `A3 -> D5b` (trimmed Step A only) | +0.00M (0%) | +0.00M (0%) | +0.01M | +0.01M | +0.01M | +$0.36B (4%) | +$0.35B |
| `A3 -> A4'` (trim to 150-250% only) | +0.48M (38%) | +0.28M (39%) | +0.40M | -0.65M | -0.15M | +$4.03B (49%) | +$2.67B |

Levels for `A4'`: offers lost `3.20M`, 400%+ entrants `2.85M`, below-400% `4.04M`, dPTC `$50.53B`. Entrant splits use annual FPL, which is the same in every base file, so the 400%+ gaps are behavioral, not relabeling.

## 3. Mechanism

1. **Shifters rise almost everywhere, in both cell definitions.** `A3 -> A4`, families: `f_138_250` +$710 to +$840, `f_250_400` +$1,090 to +$1,230, `f_gt400` +$1,700 to +$2,060. Singles: `f_100_138` falls $530 to $1,850 (the enrollees left there are poorer and get larger credits); `f_250_400` +$620 to +$1,045; `f_gt400` +$540 to +$1,100. Under annual-income cells (`D3 -> D4`) the rises are similar: families `f_gt400` +$1,560 to +$2,300. The trim changes the current-law credits assigned to each enrollee, and calibration absorbs the change into taste whatever the cell definition. Section 6 shows a dollar-for-dollar net-premium offset accounts for only part of the size of this rise.
2. **Holders inherit the taste, not the price.** About 97% of holders (all but the `2.06M` in mixed households and `1.19M` single holders with their own projected marketplace income) have no projected marketplace income, so their own credit does not change. Their no-offer marketplace utility rises only through the shifter. Mean pooled `|dWbar|` rises from `$420` to `$630` (+50%), evenly across annual bands (below 138%: `$457 -> $645`; 400%+: `$415 -> $629`) and across known firm sizes, +47% to +53% (under 100 workers `$461 -> $679`; 1,000+ `$394 -> $605`; the `4.3M` holders of unknown size rise +29%; `step2b_holders_by_band.csv`). Offers lost rise 40%-48% in every band; most in absolute terms at 400%+ (`1.50M -> 2.22M`), where 60.6M of the 102.0M holders sit.
3. **The same shifters raise direct entry.** With offers off (`kappa = 0`), the trim still adds `0.70M` entrants and cuts `dUN` by a further `0.50M`, including `+0.31M` above 400%.
4. **Step B carries it, Step A does not.** The projected-income map alone reproduces 96%-99% of every gap; the relabel composition contributes nothing to offers and `$0.36B` to dPTC.
5. **`p4` two-way offer gains are zero in every arm**: `dW < 0` in every coworker cell under ePTC, so the `T2d` channel is inert on this policy.

This is an identification issue, not a coding bug. The model gives enrollees and ESI holders in the same cell one marketplace taste. If enrollees are said to buy at a higher price or with a different option set, it concludes that everyone in the cell likes the marketplace more. Whether that is valid depends on whether the trimmed enrollees actually faced the higher price. The trim's own rationale (improper broker enrollment of people with reported 100-150% income at a $0 premium, many of whom did not choose a plan) says they did not. **Under that rationale, reallocating them up the income scale is internally inconsistent with the reason for trimming**, and the offer response it produces is an artifact. If CMS income were wrong only because enrollees really had higher incomes, the inference would be consistent with the model's maintained assumptions (including no selection on unobservables between enrollees and ESI holders in a cell); it would not thereby be validated. We think the first reading is the relevant one.

## 4. Pre-registered expectations: hits and misses

Channel shares (section 4 of the pre-registration):

| Channel | Pre-registered (offers / 400%+ / dPTC) | Observed | Verdict |
|---|---|---|---|
| 1. Shifter | 80% / 75% / 60% | About 100% of offers (`D3/D4` keeps all of it); 400%+ 58% via offers plus the direct-entry part | Direction hit; **mechanism miss**: it runs through credit levels, not cell reassignment |
| 2. Stayer windfall | 0 / 0 / $2.3B ($1.5B-$3.2B) | Descriptive stayer split (not pre-registered; `min(m0, m1)` times credit change) gives `$1.22B` | Not cleanly measured; the descriptive split is below the range |
| 3. Mixed households | 3% / 2% / 1% | 2.0% of holders; about `0.03M` of the offers gap | Hit |
| 4. CSR load / `R0` | -8% / -5% / -15% | Not isolated: `R0` and the CSR load move together with Step B (`D5a` `1.028` / `0.285`), so no arm separates them | Not tested |
| 5. Observed-choice relabel | 10% / 5% / 5% (lead; Reviewer would have said 5% or less) | About 0 and the opposite sign (singles `0.069M -> 0.058M`; families `0.074M -> 0.041M`) | Miss |
| 6. Step A composition | 3% / 3% / 2% | 0% / 0% / 4% (`D5b`) | Hit |
| 7. Direct entry | n/a / 15% / 10% | 42% / 45% of the 400%+ and dPTC gaps survive `kappa = 0` (an upper bound: this residual also holds the windfall and CSR / `R0`) | Miss (too small; `dUN` falls a further `0.50M` with offers off) |

Run-level predictions (section 5):

| # | Prediction | Result | Verdict |
|---|---|---|---|
| 1 | `A3`, `A4` reproduce Step 2 | max diff `4e-12` | Hit |
| 2 | 250%+ shifters rise at least $143 (addendum 1), families more than singles; `f_100_138` falls | Families +$1,090 to +$2,060, singles +$540 to +$1,100; single `f_100_138` falls | Hit (age gradient not checked) |
| 3 | `|dWbar|` +25%-40%; drops up in every band, most at 250%+ | +50%; up in every band; most (absolute) at 400%+ | Miss on size; hit on pattern |
| 4 | Mixed households 1%-3% of holders | 2.0% | Hit |
| 5 | `kappa = 0`: offers 0; dESI -0.05M to -0.15M; 400%+ +0.05M to +0.20M; dPTC +$1.5B to +$3.5B | 0; -0.18M; +0.31M; +$3.66B | Hit on offers; three narrow misses; **pre-stated surprise (400%+ above 0.3M) occurred** |
| 6 | `D3/D4` residual offers +0.15M to +0.40M | +1.27M (100%) | **Miss, the main one** |
| 7 | `D5a` at least 85%; `D5b` at most 15% | 96%-99%; 0%-4% | Hit |
| 8 | `A4'`: offers +0.05M to +0.35M, 400%+ 0 to +0.15M, dPTC +$1.5B to +$3.0B | +0.48M, +0.28M, +$4.03B | Miss on all three; below-150% base share falls 14.8 pts vs. `v5`'s 13.0 |

`A4'` differs from `v5` on two margins (where the trimmed mass goes, and below-100% kept at raw counts), so it is read against `A3` only. It did not reach the pre-stated surprise (more than half of `A4`'s offer gap); it reached 38%. No parameter was refit.

## 5. Reviewer's view and where we landed

The Reviewer (independent prior written before any run) also put cell reassignment at the center of channel 1 and predicted a 12%-30% `D3/D4` residual; both of us missed for the same reason. The Reviewer's reading of the results:

- **Agree** that no trim belongs in the headline and that the 150-250% rule cannot fix the problem, since any upward move of reported income raises the inferred price.
- **Changed the lead's wording.** The lead first called the effect "a calibration artifact" outright. The Reviewer argued it is an artifact because the trim's rationale says those enrollees did not face the reallocated price; the lead adopted that framing (section 3).
- **Changed the lead's `kappa` line.** The lead first proposed flagging a `kappa` refit as an owner call. The Reviewer recommended against any refit to absorb the trim, because it would hide an inflated taste parameter inside the offer elasticity and carry it into MediKids and the Buy-In, whose `dW` patterns differ from ePTC. The lead agrees. `offer_kappa` was fitted under `s14` on `v4` (D19) to CBO's `-3.5M` employer change, so `A4`'s `-5.01M` is a broken fit, not a prediction.
- **A "remove" variant** (the lead's suggestion) is right in principle, with the Reviewer's corrections: do not drop person weights; lower the 100-150% CMS counts without renormalizing other bands, lower the level target by the same mass, and let Step A relabel fewer people; remove from the bottom of the Step B income rank, or survivors still move up the map. Caveat: under ePTC the $0 premium returns at 100-150%, and a phantom-free base has no way for improper enrollment to regrow, so it may understate low-income `dMKT` and `dPTC`. Two items are unverified: how CBO 60437 treats improper enrollment, and whether the 2025 reconciliation law removed APTC repayment caps from tax year 2026, which changes the price misreporters face ex post. The Reviewer predicts a remove variant lands within `0.1M` and `$1B` of `A3`. This is a follow-on, not part of D70, and it does not block Step 3.

No unresolved disagreement remains between lead and Reviewer.

## 6. Post-hoc descriptive reads (not pre-registered)

Requested by the Reviewer after the results above. Scripts `choice_model/analysis/step2b_posthoc_reads.R` and `step2b_posthoc_avail.R`. They use no new policy scenarios: they recalibrate and, for `A3`/`A4`, re-solve the reported arms. Every check passed: shifters value-identical to the saved runs, `A3`/`A4` scorecard max difference 0, `dW` within `1.3e-11`. Outputs: `results/step2b_oep_trim_decomp_2026-12/step2b_posthoc_*.csv`.

1. **Why shifters rise (superseded by section 9).** Weighted by base predicted marketplace probability over all units in the cell (corrected: an earlier draft said "observed marketplace choosers"; weighting by observed choosers gives larger rises, singles `+$171`, families `+$123`, same conclusion; neither includes CSR out-of-pocket value), the current-law net premium per member rises `$148` (`A3 -> A4`) and `$276` (`D3 -> D4`), against shifter rises of `$646` and `$1,023`. A dollar-for-dollar offset therefore explains about 13%-19% of the family shifter rise and about a quarter pooled. The cross-cell fit is weak (R2 0.05-0.50). The family shifter enters per marketplace member (`08_family_utility.R:212`, `09_family_calibrate.R:129`), so this is not a units mismatch; the per-HIU basis gives the same answer. Availability explains about 20%-25% of the excess (shifter rise minus net-premium change), or about 16%-20% of the whole rise: 3.8% of observed marketplace choosers change their available plans, and 2.2% regain off-marketplace plans because their current-law credit falls to zero. The rest, about 60%, is unexplained. Composition cannot be the main source, because annual-income cells (`D3/D4`) hold cell membership fixed and show the larger rise. An untested candidate is aggregation: credit losses fall on a minority of choosers, so the cell-mean price change dilutes them, while the shift calibration needs tracks the affected units' price change weighted by `P(1 - P)`. The lead's hypothesis that availability is the main driver was rejected. Section 9 shows most of the remaining 60% is the family tier-constant asymmetry.
2. **Holders inherit the shifter.** Holders' own ePTC credit barely changes (`$1,783 -> $1,800`). `P(MKT | no offer)` rises from `0.119` to `0.135` at baseline and from `0.245` to `0.284` under ePTC, concentrated above 250% FPL. Of the `-$209` change in mean `dW`, `-$119` (57%) runs through `P(MKT | no offer)`, `-$6` through the net price, and `-$86` is an expansion residual. Almost all of the residual comes from holders whose off-marketplace plans are blocked once ePTCs give them a credit. That block is the same in both arms, since holders' projected income does not change, and it costs less when the marketplace shifter is higher. Counting it with the shifter, about 90% or more of the holder change runs through the shifter.

These reads leave the conclusions in sections 3 and 7 unchanged. They do mean we can say *that* the trim inflates the shifters and *how* holders inherit them, but not fully *why* the shifters rise as much as they do.

## 7. Recommendation for D70

1. **No OEP trim in any headline run.** Proportional `v5` is reported only as a labeled sensitivity ("upper bound if the trimmed enrollees faced the reallocated price"). `v5_trim150250` is not used.
2. **Headline base for Steps 3 and 4: `v4`** (the gated default), with **`v5_notrim`** as the structure sensitivity (D39a/b, `hiu` dual draw). Promoting `v5_notrim` to the default is a separate owner decision this step does not answer. The 4-seed dual noise benchmark files (`_v5`, `_s507`-`_s509`) carry the proportional trim and must be rebuilt as `v5_notrim` seeds before Step 3 uses them.
3. **No `kappa` refit** for any trim variant.
4. **D34 stays open, and the apparent progress is withdrawn.** Without the trim, 400%+ entrants are about `2.6M` against CBO's `3.5M` and dPTC stays `$46B-$49B` against `$34B-$38B`.
5. **Follow-on (owner's call on priority):** a "remove" variant as specified in section 5, with its own pre-registration and default-OFF base-file option.

## 8. Code and gates

- `base_file/R/11_marketplace_adjust.R`: `oep_trim_realloc = c("proportional", "150_250")` in `cms_marketplace_targets()` and `adjust_marketplace()`, default `"proportional"` (existing code path; rebuilding `v5` with the default is `identical()` to the saved file). Base-file argument only; no `cm_params()` field. `06_taxes_eligibility.R` untouched.
- New test `choice_model/tests/test_oep_trim_realloc.R` (13/13 pass), registered in `run_gates.sh`.
- Full `run_gates.sh` under `LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8` (2026-12-06, 39 min): all 26 steps exit 0; `ident_legacy` and `ident_new` IDENTICAL; `projid` PROJECTION IDENTICAL. The OFF path is bit-identical to the D66 reference. (A first gate run was stopped partway at an owner shutdown and is void.)

## 9. End-of-cycle review and corrections (2026-12-06, after commit `342b327`)

An end-of-cycle reviewer (Gemini 4 Neon, read-only, independent of the team) reviewed this cycle cold. Its review, addendum and the consensus are in `docs/research/results/step2b_working_notes/` (`neon_kappa_review.md`, `neon_kappa_addendum.md`, `kappa_consensus_final.md`). A further post-hoc pass (`choice_model/analysis/step2b_posthoc_tau.R`, recalibration only, shifters value-identical; `results/step2b_oep_trim_decomp_2026-12/step2b_posthoc_tau_*.csv`) confirmed its main finding.

**Family tier-constant asymmetry.** Family utility adds the marketplace shifter once per marketplace member (`09_family_calibrate.R:134`) and the tier constant `tau` once per household (`:140`), normalized so `tau[["S"]] = 0` (`:324`); `tau` also applies to off-marketplace and split-marketplace tiered alternatives. Moving a constant `c` between `tau` and `delta` shifts a family's utility by `(N - 1)c`, so the normalization is not innocuous for families. The trim strips silver CSRs from enrollees moved up the income scale; holding the tier-share target, calibration lowers `tau` B and G (`A3 -> A4`: singles B `$610 -> $144`, G `$191 -> -$124`; families B `$3,743 -> $2,219`, G `$2,115 -> $907`) and raises `delta`.

| `A3 -> A4`, per marketplace member | delta | tier-weighted net shifter | net-premium change |
|---|---:|---:|---:|
| Singles | +$226 | -$14 | +$109 (P-weighted) / +$171 (observed) |
| Families (mean N 1.93) | +$778 | +$290 | +$98 / +$123 |

Holder `dW` rises steeply with the marketplace member count of the family's no-offer option (`A3 -> A4`: singles +14%, families N1 +6%, N2 +54%, N3 +88%, N4+ +257%; `A3 -> A4'`: N1 -3%, N4+ +123%). Larger families also have larger credits, so this gradient is suggestive; a pre-registered size check attributes it (D71). The property predates the trim and is present on `v4`.

**Corrections made to this memo:** bottom line names the asymmetry; section 3 "legitimate" changed to "consistent with the model's maintained assumptions"; section 6.1 weighting description corrected. **Further caveats:** `D3 -> D4` is not a clean holdout for dPTC, since annual-income cells also move `R0` (`1.044 -> 1.060`) and the CSR load (`0.315 -> 0.295`). `offer_kappa` is a calibration target: total dESI and dUN are fitted moments, and the model is tested only on untargeted margins (400%+ share, dPTC, `dphi`, 58313, Switch A/B); CBO 60437's -3.5M is a diluted 10-year average on 2024 schedules (D40).

D70 stands and is strengthened. Follow-ups are recorded in D71.
