# v0.3.5 Final Audit (Opus, t66), 2026-12-21

**Verdict: APPROVE WITH EDITS.** Nothing blocks release. The numbers reproduce from the CSVs, and no model code or locked parameter moved. The edits fix how three disclosures are labeled; no result changes. I read files only. I ran no R, and I did not rerun any model output.

## Verified (recomputed from the files)

- **Locks.**
  - `shasum -a 256`: `v035_literature.R` = `1b40c790a64d...`, and `v035_persistence.R` = `4bebe589b16d...`. Both match D-log.
  - `git diff 15dc992` shows no change under `choice_model/R`, `choice_model/config` or `base_file`. The only tracked code edit is the mock signature in `test_medikids_v02.R`.
- **Tier 2.** `tier2_real_world_scorecard_v035.csv` vs `_v03.csv`: 44/44 rows keyed on (case, metric, scenario), max abs diff `0`, no status changes.
- **Closed form.**
  - The exact 10-yr mean of `1 - r_w^t` is `29.9837%`, so the prereg correction is right. `r_est` gives `38.63%` and the eptc_temp 10-yr closed form gives `13.75%`.
  - In-loop minus closed form, 10-yr avg: `+0.288` (perm), `+0.116` (temp), `+1.070` (MBI), `+1.239` pp (PO). Yr 10: `+0.41`, `+0.04`, `+1.54`, `+1.81` pp.
  - The temp result confirms that the symmetric post-expiry decay holds without the outer loop. MBI and PO fail the 1 pp v0.4 gate, as D12 says.
- **Tolerance audits.** All three use the gap-from-`primary_rw` basis.
  - ePTC at `1e-4`: 22/23 pass. The trip is eptc_temp Yr 10 net fed at `1.011%` (`$0.55M / $54.5M`).
  - ePTC at `1e-5`: 23/23 pass, max `0.01087%`.
  - PO at `1e-4`: 7/7 pass, max `0.00696%` (`$31k / $457M`).
  - Every sensitivity row carries `outer_tol`. Each arm's tolerance matches the dated deviation. Every row's `max_outer_gap` is below its own tolerance, except vistnes_strict_boundB (see E3).
- **Headline convergence.** All four `primary_rw` paths ran at `1e-8`; their max gaps range from `5.2e-11` to `6.7e-9`. All six r=0 scorecard rows also ran at `1e-8`, with max gap `3.3e-9`.
  - Ladder E1 to E3 are legacy 2-pass by design, with pass-2 gaps of `0.22` to `0.78`.
  - Convergence is isolated at `E4_r0_conv`: eptc_perm ESI goes `-3.538 -> -3.536M` and PO ESI goes `-3.632 -> -3.582M`. Small, and attributed correctly.
- **Arm inputs.**
  - BDS: `(1 - delta_s) r_w` = `0.8829 / 0.9037 / 0.9197 / 0.9328`.
  - Ex2: `0.8729 / 0.8670`, with both straddles correct.
  - Vistnes: `0.799`, with the strict and paired variants mapped as labeled.
- **Ledger and MBI.** The ledger residual is `0` on every ladder, path and score row. The MBI stable-sum residual is `-4.84e-14 M`.
- **PO trim.** The persistence file contains only `abraham_r_est` (`1e-8`) and `bds_replacement` (`1e-4`) for PO. The 1e-4 choice came after the PO audit passed. No omitted arm appears as a computed PO number.

## Required edits (labeling only)

**E1. Conservation misses a preregistered criterion; it is not "rounding".** Prereg section 5 requires coverage conservation `< 1e-12 M` on every year of every path. Line 98 adds "without loosening". Five rows exceed it:

| Row | Residual |
|---|---|
| `primary_rw` eptc_perm Yr 3 | `1.522e-12` |
| `primary_rw` eptc_temp Yr 3 | `1.522e-12` |
| vistnes_strict_boundA perm | `1.075e-12` |
| vistnes_strict_boundB perm | `1.178e-12` |
| vistnes_strict_boundB temp | `1.234e-12` |

The Yr 3 rows also feed the ladder `y3` and `10yr_avg` rows. The **boundA row is not disclosed** in D7 or the report.

The size is immaterial: about 1.5e-6 persons. Even so, D7 and the report's "Yr 3 rounding disclosed" should say: "preregistered `< 1e-12 M` criterion missed on 5 rows by at most 1.6x (uncompensated `p2_coverage()` sum); not loosened; fix in v0.4 with the same Neumaier sum used for MBI."

**E2. The Public Option comparator breaks the locked mapping.** The comparator lock (B3) says Urban and RAND compare only with the `r = 0` limit, and "no Year-1 path value is graded." Three places break this:
- The report tile, "Public Option (10-Yr Avg) +1.83M ... Exceeds Urban/RAND".
- The narrative, "+1.94M in Year 1 ... farther above the Urban/RAND range".
- D6, "Yr 1 insured widens to +1.95M ... farther above Urban/RAND".

The verdict does not change, because r=0 `+1.50M` is also above `+1.2M`. Reword to: "r=0 +1.50M exceeds Urban/RAND +0.16 to +1.2M (miss); path Yr 1 +1.94M / 10-yr +1.83M shown beside, not graded."

**E3. The 2-cycle is a stop-rule deviation, and the "single family" claim is not in the artifact.**
- Prereg E4 says "cap 100, stop on failure." vistnes_strict_boundB Yr 2 ended at `outer_gap = 1.80e-2`, against a tolerance of `1e-4` (perm) or `1e-5` (temp).
- `allow_2cycle` was enabled for this one arm only, after the failure was seen (`v035_phase3_eptc_last3.R:121,246`).
- The run reports half A and carries A's `P_state` into Yr 3. D10 should state those three facts.
- `vistnes_boundB_2cycle_diag.csv` records `1` holder and `10` gainer records moving by more than `1e-4`, with no id column. The report's "1 family, pid 3198702" therefore cannot be checked from the CSV. Add `pid`/family columns, or cite the log line.
- Materiality is negligible: `$2.5M` is about `0.2%` of this arm's 10-yr avg gap from `primary_rw` (`$1.33B`).

## Minor (fix if cheap)

- **M1.** `tol_audit_v035_po.csv` divides the max diff over years by the max gap over years. That is a pooled ratio, not the per-year test I asked for. The ePTC 1e-4 rows show per-year ratios run about 6x the pooled ratio, which implies about `0.04%` here, so the pass stands. State the metric's definition.
- **M2.** The CBO 3-yr ePTC comparator (`+4.0M`, 2028) is a point year. The matched path value is Yr 3 (`+3.53M`, ESI `-1.32M`), not the 3-yr in-force average (`+3.56M`). Say which one is graded.
- **M3.** `cum7_post_net_fed_b = 273.5` for eptc_perm is not post-expiry, because the policy never expires. Rename the column or blank it for permanent policies.
