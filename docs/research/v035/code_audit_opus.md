# Phase 2 Code Audit (Claude Opus 5.5, `t66`)

Date: 2026-12-19. Read-only. Scope: the working-tree `git diff` on `v0.3.5` for `00_params.R`, `11_employer_offers.R`, `16_scenario.R`, `18_ledger.R`, `26_medicare_buyin.R`, `28_public_option.R`, `21_v03_heldout.R` and `tier1_v025.R`, plus `tests/test_v035_plumbing.R`. I traced the code and did the algebra by hand. I ran no R, so I have not re-run the 17/17 tests myself.

## Verdict: APPROVE WITH CHANGES (3 blocking, all cheap; no logic rewrite)

## Verified correct

1. **Off-switch inertness (by trace).** Every new switch defaults to inert, and `cm_params()` validates each one. I traced the four legacy branches of `eo_offer_response()` against the code it replaces:
   - firms with gain;
   - firms without gain;
   - no firms with `wb_nh`;
   - no firms without it.

   Each reproduces `eo_drop_probs()`, `eo_gain_probs()` and the public freeze in the same order. The new `16_scenario.R`, `28_public_option.R` and `ledger_path_lines()` arguments pass `budget_split` and `prorate` only from `prm`, so they are inert when both are FALSE.
2. **One shared helper.** `eo_scenario()` and `mbi_offer_dv()` both call `eo_offer_response()`, and the duplicated block in R/26 is gone (B4 satisfied). The cross-implementation test exists, but only on toy data (see C3).
3. **Size binning, E2 and persistence state.**
   - `raw_noemp_size` is binned from CPS `NOEMP` before `eo_firm_rates()` overwrites `firm_size` and `P0` for matched workers.
   - E2 drops unknown sizes before the fallback and groups donors by the same CPS size the recipients carry. Recipients never enter `M`, and `P0` imputation runs only in year 1, when `P0_override` is NULL.
   - Persistence state is keyed by `src|pid`, with duplicate-key, `setequal` and NA guards. `P_prev` is held fixed across passes within a year and committed only after the year converges.
   - Freezes set `P_eff = P0`, so the carried state stays at baseline.
   - The outer loop stops on non-convergence.
4. **E3 algebra (`ledger_esi_tax_prorated`).**
   - *Below the cap, employer premium:* W = er/1.0765 and tax = W(mtr + 0.0765), which is the legacy `ledger_tax_rate`.
   - *Below the cap, employee contribution:* tax = ee(mtr + 0.0765), the legacy rate × (1 + FICA). This holds at any clipped mtr, including 0 ≤ mtr < 0.0765.
   - *NA mtr below the cap* reproduces the legacy 0.0765 convention.
   - *Above the cap:* PolicyEngine's MTR comes from a +$100 wage bump (`run_pe.py:291-307`), so it already excludes employee OASDI there. `on_w_hi = mtr_c + r_hi` does not subtract it twice.
   - *Cap crossing:* matches `cm_esi_pt_wage()`.
   - *Routing:* all three ledger routes, `mbi_ledger` and `po_exclusion_split` go through `ledger_esi_tax_state()` with `prorate` read from `prm`. With `prorate = FALSE`, the legacy `budget_split` output is unchanged.
5. **MBI conservation.** `Pi` is nonzero only on `kk × MBI_VAR_COLS`, so `fPM = fP − fPB` is the exact complement. Neumaier summation is correctly implemented, and there is no residual plug.
6. **Held-out silver shock.** `v025_silver_net_charge()` shocks only the net-silver leg `C[SMkS] − C[Sk]`. The legacy series is kept beside it. The Tier 1 calibration shock is a per-member dollar amount, so it is unaffected.

## Blocking

**C1. E3 makes two changes under one switch.**
- `prorate = TRUE` also moves EF2/EPO2/ECD2, S2/SPO2/SM2*, and holder 2's half of S12/SPO12 onto holder 2's MTR and wages (`ledger_holder_pids()`, `mtr_h2`, `wages_h2`). The legacy code priced every family plan at holder 1's rate.
- That is a real correction, but it changes ledger totals for *below-cap* two-earner families. The prereg's E3 is defined as cap proration with an exact below-cap identity, and the unit test checks that identity only at a fixed mtr.
- *Fix:* report E3a (holder-2 attribution, cap off) and E3b (+ room-based cap) as separate rungs, and amend the E3 text and direction.
- *Related (PO + E3 only):* for S12/SPO12, the public plan (`f_pub` share ½) is split half to each holder rather than assigned to the eligible holder. Base dollars still match legacy; tax rates are mixed. Either assign the plan to the eligible holder if `po$esi` identifies them, or disclose it as an approximation.

**C2. Two unconditional MBI changes break the "E0 bit-identical" stop rule.**
- `mbi_f_state()` (`fP − fPB` replaces `fP·(1 − Pi)`) and `mbi_coverage()` (blocked Neumaier sums replace `rowsum`) are not behind a switch. Both move MBI outputs at about 1e-15 relative error, so stop rule 1 cannot pass as written.
- *Fix:* amend stop rule 1 to "all sections bit-identical except MBI, which is within 1e-12 M (max diff reported)", or gate both changes behind `mbi_stable_sum`. I recommend the amendment: this is the hygiene fix the prereg asked for.
- `eo_holders()` and `eo_gain_universe()` also now always add `PEMLR` and `raw_noemp_size` columns. Confirm the fixtures compare outputs, not `identical()` holder tables.

**C3. Real-data inertness is not yet shown.**
- All 17 plumbing checks use synthetic toy tables.
- Before any Phase 3 score, run with every switch off:
  - `check_v02_fixture` (6/6 MATCH);
  - E0 reproduction of v0.3.0 for all 6 policies, with two-way offers and synthetic firms on.
- Then, on the real `base_cal`, run the `mbi_offer_dv()` (inert buy-in) vs `eo_scenario()` single-pass test with E1, E2 and E4 each on.
- Phase 3 starts only when these pass.

## Phase 3 run requirements (not code bugs)

- **R1. Use the same convergence for path and static.** `eo_persistence_path()` forces `offer_outer_tol = 1e-8`, while the static headline runs the legacy 2 passes. The `r = 0` long-run limit published beside the path must use the same tolerance (`score_policy` with `offer_outer_tol = 1e-8`). Report the legacy 2-pass vs converged gap as its own line, as prereg E4 requires.
- **R2. E3 wage coverage.** Missing `pe_wages` is treated as below the cap (`room = Inf`) without any warning. Report the ESI-weighted share of policyholders with NA wages, and the count of cap crossers.
- **R3. Disclose negative on-budget shares.** Workers whose MTR is clipped to 0 (EITC phase-in) now get an on-budget share of −0.0475 and an off-budget share of 0.124. The identity forces this, so it is correct, but disclose it.
- **R4.** The E2 held-out masking validation near the $5k cutoff is not implemented yet.

## Non-blocking

- **N1.** On convergence, `eo_scenario()` and `mbi_solve()` break before re-solving. `lp`, `dv` and `hist` are therefore from pass k−1, while `holders` and `P_state` are from pass k. The gap is under 1e-8, so this is fine; a comment would help.
- **N2.** In the no-firms fallback, `eo_worker_r()` gives every row the `lt25` rate. Gainers whose cell has no holders get an NA `P0`, so their `P_state` is NA and year 2 stops at the keyed lookup. This is not a headline path; refuse `offer_persistence_r` there up front.
- **N3.** `eo_persistence_path()` turns offers mode `"none"` into `"perm"`. Add a stop.
- **N4.** The no-firms gain path now applies `pmin(1, ·)`. That differs from `eo_gain_probs()` only if `offer_gain_scale > 1`.
- **N5.** A data.table scoping hazard, inherited from `eo_drop_probs()`: `hd[, `:=`(dW = dW, ...)]` silently ignores the argument if `h` ever carries a `dW` column. Renaming the argument (`dW_in`) is a one-line fix.
