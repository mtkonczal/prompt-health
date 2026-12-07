# D34 held-out stock test: PROMPT's enhanced-credit marketplace vs CMS PY2024

December 7, 2026. Protocol: `docs/research/decisions/aca_cms_stock_test_decisions.md` and `docs/research/preregistrations/aca_cms_stock_test_expectations.md` (commit `8bc11c7`). Outputs: `results/aca_ptc_reconciliation/cms_test/`. Reviewed by Reviewer2 (`d34_working_notes/reviewer2_ruling_1.md`): verdicts stand as registered; interpretation corrected below. **Correction:** an earlier version said the Final Reviewer was retired before signing off. That was wrong. Its ruling 4 (`final_reviewer_ruling_4.md`, approve with seven changes) was written at 10:23, one minute before the protocol commit, and the Conductor missed it. Disposition is in the last section. P1 and P3 are **cross-vintage** comparisons (model at 2026 prices, CMS at 2024 prices); ruling 3 counts only matched-price failures against the model's behavioral margins.

## Result: stock test FAILS (2 of 3 primary endpoints)

| Endpoint (PY2024, held out) | CMS point [worst-case bounds] | PROMPT (enhanced, CY2026) | Model minus CMS | Verdict (±5 pp) | Pre-registered expectation |
|---|---:|---:|---:|---|---|
| P1 share of selections at or above 400% FPL | 7.3% [5.4%, 11.2%] | 18.9% | +7.7 to +13.5 pp | **Fail** | Fail high or inconclusive: hit |
| P2 share aged 55-64 (of 0-64) | 24.4% | 22.0% | -2.4 pp | Pass | Within 5 pp: hit |
| P3 bronze share within 400%+ | 58.9% [46.4%, 68.1%] | 78.6% | +10.6 to +32.3 pp | **Fail** | Fail high: hit |

Replications: PY2022 P1 inconclusive (+4.8 to +12.9 pp), P2 fail low (-6.3 pp); PY2023 P2 fail low (-5.4 pp). PY2025 (not held out) matches PY2024: P1 fail, P2 pass, P3 fail. Not computed because of `NR` cells: PY2022 P3, PY2023 P1 and P3.

## What it means (revised after Reviewer2)

- **At 2026 prices, PROMPT's enhanced-credit stock has more people at or above 400% FPL than the observed PY2024 stock, on the model's income measure.** About 38% of the model's 4.03M at or above 400% receive zero credit, 1.06M of them split ESI and marketplace members, mostly baseline stock. Those people carry no credit dollars and in CMS data would sit largely in `FPL_OTHR`. Counting only positive-credit people (2.49M), the excess is about 1.7x the CMS point (1.50M) and near parity with its upper bound (2.36M) [Reviewer2 arithmetic, post hoc, descriptive].
- **Price vintage and income concept are not bridged.** Above 400%, the enhanced credit is positive while the benchmark exceeds 8.5% of income, so the income ceiling for a credit moves one-for-one with benchmark prices, which rose substantially from PY2024 to PY2026. The gap cannot yet be split between vintage and behavior. CMS uses attested projected income; PROMPT uses annual CPS income for entrants. The ratio of 400%+ to 150-400% still differs about 2.4x, so income concept is unlikely to explain all of it.
- **The size and age of the high-income response remain untested.** A stock test cannot measure a response. On the available margin the model stock is **younger** than observed: the 55-64 share is within margin in PY2024-25 and low in PY2022-23; ages 0-25 are 28.8% of the model stock vs 20.6% in CMS PY2024. The trace's age concentration among high-income entrants remains a hypothesis that this test neither supports nor weakens.
- **Plan choice is misspecified at higher incomes.** Bronze fails at both bounds, and the model has almost no silver above 200% FPL (1-5%). Recorded as a specification issue; any fix needs its own pre-registration and a default-OFF switch.
- **CBO as yardstick.** CBO's 3.5M increase above 400% exceeds the entire observed PY2024 400%+ stock even at its upper bound. Either both tax-income models over-respond or attested and tax income differ materially at the top. This test cannot tell which. Neither CBO nor CMS is a calibration target.
- **Next:** two descriptive reads (model current-law stock on CMS bins; positive-credit recut), then a pre-registered PY2025 to PY2026 expiration contrast at 2026 prices, labeled previously inspected and not held out, with a ratio band for first-year muting. Later: ACS PUMS direct-purchase age by income (held out, tests "too old"), and a PY2024-price bridge run.

## Deviations from protocol (Conductor rulings, disclosed; accepted by Reviewer2)

1. Replication-year `NR` cells: endpoint marked "not computed", with no imputation and no states dropped. The primary year had none. This rule was not registered in advance (ruling 4 item 5 asked for it).
2. PY2024 P3 bounds: three metal rows report `FPL_OTHR` as `NR`; their unknown-income share was set to the residual of the eight reported band shares, floored at zero. Point estimates do not depend on this, and P3 fails at both bounds.

## Not established

The size of the high-income behavioral response; the age of high-income entrants; credit per enrollee by income (no CMS table exists). No parameter or default changes from this test. D34 stays open.

## Disposition of Final Reviewer ruling 4 (approve with changes)

1. P1 joint Manski bounds with `Age_GE65`: implemented; Reviewer2 reproduced 0.0542 and 0.1117 from the ruling's formula.
2. P3 bounds and `NR`: tier bounds implemented; `NR` residual used (upper end of the ruling's interval); `Age_GE65` omitted from P3 without being registered as a limitation. Not adopted in full.
3. 400% boundary: not adopted. The model script uses right-closed bands (`> 400%` for the top bands), matching CMS; the documents say "at or above". Boundary mass about 0.001M.
4. Yearly comparability shifters: not adopted; needed before the PY2022-23 P2 fails can be read.
5. Geography, sign and replication `NR` rules: sign (model minus CMS) and 50 states plus DC used but not registered; `NR` rule applied ad hoc (deviation 1).
6. Secondary credit reporting (recipient share, APTC per all enrollees): partly; model side reports both, CMS side has no comparable by-FPL table.
7. Output paths: script output matches `cms_test/`; the decisions file names only `model_side.csv`. Not adopted in the documents.
