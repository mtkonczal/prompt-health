# Medicare Buy-In at 55: decisions and expectations (PRE-REGISTRATION, D28; 2026-12-02)

Status: written and committed BEFORE any buy-in scenario is solved. No buy-in number exists when this is committed. Code: `choice_model/R/26_medicare_buyin.R`; runner: `choice_model/analysis/run_medicare_buyin.R`; outputs: `results/medicare_buyin_2026-12/`. Later changes go in dated addenda below the line at the end; this text is not rewritten.

## 1. Policy scored

A Medicare buy-in for lawfully present people aged 55 to 64 (`mbi_min_age = 55`), CY2026 static, current-law 2026 credit schedule (enhanced credits expired), no phase-in. People already on Medicare under 65 (SSDI, ESRD) and other held-constant groups stay held constant. The buy-in premium is community rated across 55 to 64. Premium tax credits may be applied to the buy-in premium in the headline (`mbi_ptc_elig = TRUE`), computed on the ACA silver benchmark of the enrolled coverage family. No employer-offer response (households only); no change to Medicaid eligibility.

## 2. Fixed decisions

1. **Baseline.** `cm_params("s14")`, `calibrate_baseline()` on `asec2026_persons_v4.rds`, current law 2026. No shifter, beta, rho or kappa is refit. The buy-in alternative takes the Marketplace taste shifter of the person's cell (`mbi_delta = 0`); this is an assumption, not an estimate.
2. **Spending by service.** MEPS-HC 2023-24, ages 55-64 with any private coverage, aligned to NHEA as in the base file; shares of A (inpatient + home health), B facility, B professional, D, other by the model's 16 spending groups (`choice_model/data/meps_55_64_service_shares.csv`).
3. **Prices.** Medicare-priced spending = commercial / ratio; ratios 2.282 hospital, 1.466 physician (CBO WP 2020-08, linear 2020 to 2030), 1.125 Rx. Dental, vision and other equipment are not covered. No induced utilization from the richer design (flagged: understates cost of `ffs_medigap`).
4. **Designs.** `ffs_medigap` (headline: FFS + Plan-G-style statutory wrap, admin 3%, wrap load 15%), `ma_integrated` (A+B cost sharing capped at $5,421, admin 9%, utilization factor 1.0), `ffs_bare` (no A/B cap, admin 3%). 2026 CMS cost sharing (A $1,736; B $283 and 20%; D $615, 25%, $2,100 cap).
5. **Pools.** `standalone_55_64` (headline): premium = loaded average cost of enrollees, solved jointly with the ACA single risk pool (MKT + OFF, silver loading). `pooled_65p`: premium fixed at the loaded average cost of every eligible person; enrollee cost above receipts is federal.
6. **COBRA / retiree.** Headline reprices 55-64 ESI policyholders who are unemployed (PEMLR 3-4) at 102% and retired (PEMLR 5) at 50% of the KFF 2025 full premium x 1.06, after tax, in the reference AND the scenario, without recalibration. The repricing-only baseline drift is reported.
7. **Families.** Composite (mBk pattern) with `mbi_lambda = 0.1` (index scale; `lambda / mu_MKT = 0.2`), sensitivity 0.5.
8. **Ledger.** CY2026 $B; deficit-increasing positive. Net federal = change in PTC (ACA plans and buy-in) + change in federal Medicaid - ESI exclusion revenue gain (JCT-style, on-/off-budget split) + buy-in outlays - buy-in premium receipts. Retiree-ESI crowd-out is a memo line only.
9. **Arms (one batch, one runner, all written to disk before any is read).** Headline H: `ffs_medigap`, standalone, PTC on, COBRA/retiree on (50%), lambda 0.1. Grid: design (3) x pool (2) x PTC (2) at COBRA/retiree 50% (12 cells, includes H); retiree share 30% and 70% at H; COBRA/retiree off at H; lambda 0.5 at H. 16 cells; references solved once per repricing setting.
10. **Voids.** Non-convergence of the ACA root or of the buy-in premium (|AC - P| >= $0.50 after 30 outer steps) voids the cell; the cell is reported as void, not rerun with changed settings. An unraveled standalone pool is a result, reported as such.

## 3. Expectations (mechanism first)

1. **Premium level.** Medicare pricing cuts covered spending of the 55-64 group to roughly 55% to 62% of commercial. Loaded average cost of all eligible persons (`P_pop`) under `ffs_medigap` should fall between $10,000 and $15,000 per year. Mechanism: price ratios, not utilization. `ffs_bare` P is 8% to 15% below `ffs_medigap` (no wrap); `ma_integrated` sits between them.
2. **Selection inside the buy-in pool.** Enrollees come mainly from the 55-64 nongroup market (unsubsidized above 400% FPL first, where the 3:1 age curve makes ACA premiums highest for ages 60-64) and from the uninsured. Standalone P exceeds `P_pop` by 2% to 12%. No unraveling in any design.
3. **Take-up (headline).** 1.0M to 3.5M enrollees, most from MKT and OFF, then UN. Few leave ESI (active-worker contributions are far below a $12,000+ community-rated premium); dESI between 0 and -0.4M.
4. **COBRA / retiree switch.** Small effect (under 0.2M on take-up) because even 102% of an average single ESI premium (about $9,900) is below the buy-in premium for this age group. Retiree share 30% vs 70% moves take-up by less than 0.15M.
5. **ACA pool.** 55-64 enrollees are under-charged relative to cost under the 3:1 age band, so their exit lowers the ACA premium factor: phi falls 1% to 6%. That lowers benchmarks and PTCs for everyone who stays, including units with no eligible member (secondary saving, negative sign).
6. **Federal cost (standalone).** PTC change negative overall (-$1B to -$8B): the benchmark falls, and credits applied to the buy-in are bounded by what those people already received. Buy-in net zero by construction. ESI offset and Medicaid near zero (under $0.5B in absolute value).
7. **Pooled_65p.** More take-up than standalone (lower P), positive buy-in net federal cost equal to the selection gap times enrollees ($0.5B to $5B).
8. **PTC off.** Take-up falls by more than half; subsidized marketplace 55-64 stay; PTC savings shrink toward the pool effect only.
9. **Design ranking of take-up.** `ffs_bare` lowest (uncapped 20% coinsurance carries a large variance penalty at rho = 2e-4); `ma_integrated` and `ffs_medigap` close, order not predicted.
10. **Uninsured.** dUN between -0.1M and -0.8M; mostly 55-64.

What would surprise me: phi rising, unraveling, dESI below -1M without an offer response, or take-up above 5M. Each would be reported beside its mechanism check, not tuned away.

---
Addenda (dated, below this line only).

**Addendum 2026-12-02 (disclosure, before the batch).** The expectations above were written before any buy-in evaluation existed. Before this file was committed, `tests/test_medicare_buyin.R` ran one NON-equilibrium evaluation as a plumbing check (headline design, buy-in priced at `P_pop` = $11,282, ACA factor at the reference): fw-weighted take-up 4.54M, enrollee loaded cost $10,663 (below `P_pop`). No equilibrium cell, ledger or grid result was seen. The expectations are left exactly as written; item 2 (standalone P above `P_pop`) and item 3 (take-up 1.0M to 3.5M) may now be at risk, and will be graded as written.

**Addendum 2026-12-02 (code error, rerun).** The first batch (v1; outputs kept in `results/medicare_buyin_2026-12/v1_duplicate_variant_bug/`) had a code error in the family composite: when every non-public member of an HIU moved to the buy-in, the identical "all on the buy-in" pattern was offered in up to seven columns (mB, mS, mG, oB, oS, oG, UN), each carrying its column's tier offset, so the GNL counted one alternative several times. Found by a post-batch diagnostic (family buy-in mass concentrated in mB, SM1B and oB). Fix: a nongroup-column variant exists only if a member stays on that column's plan; PUB and SPO variants only if a member is on Medicaid; a unit test now asserts every HIU's variants are distinct patterns. No setting, parameter or expectation changed. The batch is rerun once (v2) under this rule; v1 and v2 are reported side by side.

**Addendum 2026-12-02 (outer solver unraveling and discontinuity rule).** Post-v2 grid scans of `h(P) = AC(P) - P` across `$4,000` to `$40,000` confirmed that the two v2 VOID cells (02 `ffs_medigap` standalone no PTC, and 06 `ma_integrated` standalone no PTC) are genuine adverse-selection unraveling (`h(P) > 0` across all viable enrollment; cell 06 shows noisy `h < 0` only above `$20,000` where enrollment has collapsed to `< 1,000` persons), and that cell 13's 23-step convergence was caused by a single household crossing the hard budget-constraint cliff at `$11,496.60` (`h` jumps from `+$8.44` to `-$0.28`). `mbi_outer_solve()` is updated to use safeguarded secant-bisection once a viable sign change is bracketed, treat `h(P) > 0` across the viable scan grid (with a `min_enr = 1,000` persons floor) as `UNRAVELED`, and stop cleanly at budget-cliff discontinuities (`hi - lo <= tol_P = $1.00`, `discontinuous = TRUE`). No economic parameters or expectations changed.
