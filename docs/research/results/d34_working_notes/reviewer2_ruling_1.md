# Reviewer2 ruling 1: D34 CMS PY2024 stock test (protocol, deviations, interpretation, next test)

2026-12-07. Read-only review of `8bc11c7` (protocol, model side) and `9f1b9c6` (CMS side, results memo), with Reviewer ruling 3, Final Reviewer ruling 4 (untracked) and the committed CSVs in `results/aca_ptc_reconciliation/cms_test/`. Figures marked **[R2 arithmetic]** are my sums of committed CSV cells. They are post hoc and descriptive and cannot replace a registered verdict. I ran no code.

## Summary ruling

- **Verdicts stand as registered.** P1 fail, P2 pass, P3 fail, stock fail. Nothing is re-scored.
- **The interpretation is overstated on P1 and on age, and understates vintage and income concept.** The test shows that PROMPT's reform stock has too many people *classified* at or above 400% FPL *at 2026 prices*. It does not show that the high-income entry response is too large, and it does not show that entrants are too old. About 38% of the model's 400%+ stock receives zero credit and carries no PTC dollars.
- **Accept both deviations.** Both are conservative and neither changes a primary verdict.
- **Next test: agree with the PY2025 to PY2026 expiration contrast, with conditions.** It is the only observed policy contrast at the right price vintage. Register it as previously inspected and not held out. Two near-free descriptive reads should come first.
- D34 stays open. No parameter, default or release-gate change.

## 1. Does the protocol meet ruling 3?

Mostly yes. Four gaps remain, and the first matters for interpretation.

| Ruling 3 requirement | Status |
|---|---|
| Held-out year, provenance check, frozen sources (md5), replications labeled, PY2025 labeled not held out | Met |
| Own-age and FPL margins separately; bronze within high income; no pooling; joint endpoints declared infeasible in advance | Met |
| Unknown income bounded; 65+ handled; ±5 pp margins; three-way verdict; no averaging across endpoints | Met. I checked the PY2024 P1 interval against Final Reviewer ruling 4's joint formula, [max(0, H−A)/(R+O−A), min(H+O, R+O−A)/(R+O−A)], and it reproduces 0.0542 and 0.1117 |
| Dollar comparisons descriptive only, no price bridge | Met |
| **Price vintage for composition endpoints.** Ruling 3 item 4: "For testing take-up or tier composition, probabilities must also reflect historical prices and eligibility." Otherwise report as descriptive | **Not met.** P1 and P3 compare a 2026-price equilibrium with a 2024 observed stock. The verdicts stand as registered but must be labeled **cross-vintage**. Under ruling 3, only "a stock failure at matched prices challenges the corresponding model margin" |
| Universe alignment (unsubsidized, unknown income) | **Partly met.** CMS FPL bands cover consumers who applied for financial assistance; enrollees who did not apply sit in `FPL_OTHR`. The model assigns every enrollee, including those with zero credit, to an FPL band. The Manski upper end absorbs part of this, but the model side was never aligned. See section 3 |
| Record yearly comparability shifters (unwinding, state BHP or platform changes, CT/MN/NY `FPL_OTHR` definitions) | Not done. It is needed before the replication-year P2 fails can be read |
| Design-based model uncertainty | Skipped and disclosed. Accepted. Every fail lies at least 2.7 pp outside the margin |
| APTC by metal across incomes (available in the metal file) | Not reported. Minor; add it as a descriptive table |

**Process point.** Final Reviewer ruling 4 has a timestamp of 10:23. The protocol commit has a timestamp of 10:24. The memo and commit message say that the Final Reviewer was "retired before signing off." That is not accurate: ruling 4 approved the protocol with seven changes. Item 1 is implemented correctly. Item 2 is partly implemented: P3 omits `Age_GE65` without registering the omission. Items 3 to 7 were not adopted, and item 5 caused deviation 1. Commit `final_reviewer_ruling_4.md` and add an item-by-item disposition to the memo. This does not invalidate the test. It is a record-keeping requirement.

## 2. The two deviations

1. **Replication-year `NR` cells → "not computed": accepted.** This is the conservative choice and leaves the primary year unaffected. The protocol should have specified it in advance, as ruling 4 item 5 required, so the memo should call it an unregistered rule. A labeled descriptive sensitivity that drops the named states is allowed: DC for PY2023 P1, NV/NY for PY2022 P3 and DC/NM/NY for PY2023 P3. Do not issue verdicts from it. Dropping NY is not innocuous because of the Essential Plan.
2. **PY2024 P3 `FPL_OTHR` `NR` in three metal rows → residual share: accepted.** The residual, 1 minus the eight reported shares, is the upper end of ruling 4's interval [0, 1 − sum], so it widens the P3 bounds. P3 fails even at its lower bound, +10.6 pp. Fix the script header (`cms_stock_compare_cms.R:21`), which still says that any `NR` stops the run.

## 3. Interpretation: supported, overstated or understated?

**(a) "Too many high-income enrollees": supported in direction, overstated in magnitude and fiscal relevance.**

- **Zero-credit people make up much of the 400%+ excess.** [R2 arithmetic] Of the model's 4.03M at or above 400%, 2.49M are on positive-credit alternatives. The remaining 1.54M have zero credit, and **1.06M of them are split ESI+marketplace members** (0.29M at 400-500% and 0.76M above 500%, `model_scen_by_fpl_coverage.csv`). Most of those split members are baseline stock, not entrants: the reconciliation shows a split gain of only 0.093M. In CMS data, a zero-APTC on-exchange enrollee who did not request assistance is in `FPL_OTHR`, not a 400%+ band. These people carry **no PTC dollars**, so they cannot explain D34's dollar gap. Before any further use, confirm that 1.06M zero-credit split members above 400% is plausible: worker on ESI, family members in nongroup coverage with no credit, mostly in the baseline.
- **Fiscally relevant comparison.** [R2 arithmetic] The model has 2.49M positive-credit people at or above 400%. CMS has 1.50M 400%+ selections at its point estimate and at most 2.36M, which assumes that all unknown-income enrollees are high income. The excess is about 1.7x at the point and 1.06x at the CMS upper bound. The "2.6-fold" statement in the memo compares all 4.03M model people, including zero-credit people, with the CMS point estimate.
- **Vintage is first order at 400%+, not a footnote.** Under the enhanced schedule above 400%, a credit is positive when B > 0.085 × income. The income ceiling for eligibility therefore scales one-for-one with the benchmark. Benchmark premiums rose substantially from PY2024 to PY2026. By recollection, KFF's age-40 average benchmark was about $477 in 2024 and $625 in 2026, roughly +30%. This figure is **not verified**; check the KFF benchmark tracker. The model's constructed level is $671. A 30-40% benchmark difference shifts the positive-credit ceiling by 30-40% in income. That margin is exactly the one P1 measures. The memo's claim that vintage is "unlikely to explain a 2.6-fold share" is unsupported until a price bridge exists. I do not claim that vintage explains the gap. I rule that the gap cannot yet be attributed between vintage and behavior.
- **Income concept.** CMS FPL is attested projected income at application. For entrants, PROMPT uses annual CPS income, the concept closest to tax income and to what CBO's model uses. The model's lowest bands are a mirror image: 100-150% is 30.6% in the model and 45.7% in CMS, a gap partly attributed to known income misattestation at the $0-premium threshold. The ratio of 400%+ to 150-400% is robust to that inflated bin, and it still differs by about 2.4x [R2 arithmetic: model 0.38, CMS 0.16]. Income concept is therefore unlikely to explain the whole gap. It does, however, make the CMS stock a weaker standard for a tax-concept model than the memo states.

**(b) "Too large and too old" entry response: overstated; remove from the memo's D34 bullet.** A stock test cannot measure a response, and the memo's own "Not established" section says so. The "For D34" bullet contradicts it. "Too old" is not supported by this test. On the available margin, the model's whole stock is **younger** than observed [R2 arithmetic]: ages 0-25 are 28.8% of the model stock and 20.6% of CMS PY2024; ages 35-64 are 54.7% and 62.6%. P2 passed narrowly in PY2024 (−2.4 pp) and PY2025, and failed low in PY2022 (−6.3) and PY2023 (−5.4). "Overall age mix is fine" should read: "the 55-64 share is within margin in PY2024-25 and low in PY2022-23; the model stock is younger than observed." The trace's age concentration among high-income entrants remains a hypothesis, as the Conductor says, and this test neither supports nor weakens it.

**(c) P3 bronze: supported.** It fails at both bounds. Also report the full tier distribution by band as a descriptive table. The model has almost no silver above 200% FPL: 4.9% at 200-250%, 1.2-1.7% above 250% (`model_scen_by_fpl_tier.csv`). That is a larger specification signal than the bronze share. The mechanism that "entry looks cheaper" is plausible through the nest inclusive value, but this test does not establish it.

**(d) "Observed enhanced-year stock is a stronger standard than CBO": partly agree.** It is stronger for stock levels measured on the same income concept. It is not yet stronger for a tax-concept entrant count. One point supports the Conductor more than the memo says: CBO's 3.5M increase above 400% **exceeds the entire observed PY2024 400%+ stock even at its upper bound (2.36M)**. Two independent tax-income models therefore exceed CMS's attested high-income count by a wide margin. Either both over-respond, or attested income and tax income differ materially at the top. This test cannot distinguish those explanations. In any case, neither CBO nor CMS is a calibration target (D28).

**Wording for the memo's D34 bullet:** "At 2026 prices, PROMPT's enhanced-credit stock has more people at or above 400% FPL than the observed PY2024 stock, on the model's income measure. Roughly 40% of the model's 400%+ stock receives zero credit. The positive-credit excess is about 1.7x at the CMS point and near parity at its upper bound. Price vintage and income concept are not yet bridged. The size and age of the high-income response remain untested."

## 4. Next test

**Agree with the PY2025 to PY2026 expiration contrast as the next registered test, with these conditions.**

1. **Label it in-sample-adjacent.** v4 maps baseline enrollees' projected income onto the **PY2026** OEP distribution (`11_marketplace_adjust.R:55-66`), so the model's current-law 400%+ share is partly fitted. PY2025 margins were inspected in `oep_2025_2026_change.R`. Register it as "previously inspected, not fitted" and say what it can and cannot reject. Its advantage is decisive: it compares at **2026 prices**, which removes the vintage problem.
2. **Estimand.** Compare the change in 400%+ selections and in each band share with the model's current-law minus enhanced change by PUF band (`--side=base` and `--side=scen`). Report positive-credit and all-people versions separately.
3. **First-year versus long-run.** The model is a permanent equilibrium. One OEP after expiration, auto re-enrollment and inertia mute the observed exit. A model change larger than the observed one-year change is therefore expected. Register a ratio band in advance, for example model/observed within [1, k], with a stated reason for k. Do not use ±5 pp.
4. **Effectuation.** Non-payment by auto re-enrolled people whose premiums turned positive appears after OEP. Pair OEP selections with early-2026 effectuated state totals as a bound. They have no FPL margin, so treat them as descriptive.
5. **Other 2026 changes.** Before reading the numbers, list the 2026 changes that affect the comparison: the 2025 Marketplace Integrity rule provisions in force for PY2026, program-integrity removals concentrated at 100-150%, OBBBA provisions effective for tax year 2026 such as excess-APTC repayment, and the 2026 premium increase, part of which is itself a response to expiration. Verify each item; I list them from memory.
6. **Same `FPL_OTHR`/65+ Manski treatment as this test.** Also align the universe: put the model's zero-credit, non-applicant analog into OTHR, or bound it.

**Before that test, two near-free descriptive reads (no new scenario).** (i) Run `cms_stock_compare_model.R --side=base` on the existing trace file. It gives the current-law 400%+ stock and its zero-credit and split composition. If the base already roughly equals the observed enhanced-year 400%+ stock, nearly all of the reform increase is excess. (ii) Add the positive-credit and split-ESI recut of P1 above to the memo as post hoc descriptive analysis.

**Two further tests, ranked after the expiration contrast:**

- **Joint age by income, held out: ACS PUMS direct purchase, under 65, POVPIP by AGEP, 2023-2024.** This is the only public source I know of with a joint age-by-income cross-tab for nongroup coverage. It uses an annual income concept close to the model's. It directly tests "too old within 400%+," which the OEP files cannot. Caveats: direct purchase includes off-exchange and non-ACA plans and is misreported, which needs a stated adjustment. First run a provenance check that ACS has not entered the v4 build.
- **Vintage bridge (scenario run; preregister under D28):** enhanced schedule at PY2024 benchmark levels, using `prem_scale` or state 2024 SLCSP ratios, with d72 calibration fixed. Recompute P1 and P3. This is the matched-price comparison ruling 3 requires before the P1 and P3 fails can count against the behavioral margin.
- A tax-concept check against IRS SOI PTC returns by AGI class (ruling 1, item 5) remains the only route to realized dollars. It is lower priority because AGI classes do not map cleanly to FPL.

## What is acceptable for the model now

No parameter, default or tier-constant change follows from this test. Recording the P3 tier-choice failure and the near-absence of silver as a specification issue is acceptable. Any fix would need its own preregistration and a default-OFF switch. The D33/D34 release gate is unchanged.
