# Technical Addendum: Family `tau` Non-Invariance, `D3/D4`, and `p4` Offer Checks (Gemini 4 Neon)

Follow-up to `neon_kappa_review.md` (the 800-word cap left out the algebraic proof, two cheap verification checks, and three Step 3-4 housekeeping points). Read-only; no R run.

## 1. Algebraic proof: `09_family_calibrate.R:140` is not gauge-invariant

In singles (`choice_model/R/05_calibrate.R:57, 99`), every row has one person, so `Sh[a] = delta[g, cell] + tau[tier]`. Adding any constant `k` to `tau_B, tau_S, tau_G` and subtracting `k` from every `delta_MKT` and `delta_OFF` leaves all utilities and probabilities identically unchanged. Pinning `tau[["S"]] = 0` is a harmless normalization.

In families (`choice_model/R/09_family_calibrate.R:134, 140, 324`), `delta` scales by member count `N_t(alt)` while `tau` enters once per HIU:

```
Sh(h, m_t) = N_MKT(h) * delta_MKT[cell(h)] + tau_t      (t in {B, S, G})
```

The same structure applies to `oB/oS/oG` (`N_OFF * delta_OFF + tau_t`) and `SM1*/SM2*` (`choice_model/R/08_family_utility.R:40-41`). Now shift all three tier offsets by a constant `k`: `tau'_t = tau_t + k` (for example, changing the reference normalization from `tau[["S"]] = 0` to `tau[["B"]] = 0` sets `k = -tau_B`). Preserving every family's utility requires `delta'_MKT - delta_MKT = -k / N_MKT(h)`. Because `N_MKT(h)` varies across families inside a cell (`1, 2, 3, 4, ...`), no cell-level scalar `delta_MKT` can absorb `k`. Instead, recalibrating to the cell's member target shifts `delta_MKT` by roughly `-k / N_bar_base`, where `N_bar_base` is the mean `N_MKT` of base-year MKT choosers in that cell. Every family `h` in the cell then experiences a net utility shift across marketplace plans of roughly:

```
dSh(h, m_t) approx k * (1 - N_MKT(h) / N_bar_base)
```

Two consequences follow:
1. **Even on untrimmed `v4` or `v5_notrim`, the arbitrary choice `tau[["S"]] = 0` injects an undocumented family-size gradient into every family `MKT` and `OFF` utility.** Switching `tau[["S"]] = 0` to `tau[["B"]] = 0` changes `A3` policy scores, even though a tier-offset normalization should have zero empirical content.
2. **Any shock that alters the base CSR mix (any OEP trim, a "remove" variant without an adjusted `tier_share_target`, or 2025-2026 income uprating) moves `tau_B` and `tau_G` relative to pinned `tau_S = 0` and spills into untouched `400%+` cells.** In `f_gt400`, base MKT buyers are small (`mean_n_mkt = 1.22` in `a_31_50` and `1.47` in `a_51p`, `step2b_posthoc_price_units_by_cell.csv:12-13`). When `tau_B` and `tau_G` fall (`k < 0`), `delta_MKT` rises to protect small base buyers (`+$1,121` to `+$1,145`/member in `A4p`, `step2b_shifters_by_cell.csv`), giving larger `400%+` ESI-holder families (`N_MKT >= 2`) a large net windfall (`k * (1 - N_MKT / N_bar_base) > 0` on Bronze/Gold and `N_MKT * d_delta > 0` on Silver).

**Structural fix (default-OFF candidate, pre-registered):** multiply `tau` by nongroup member count (`(tcN[["MKT"]] + tcN[["OFF"]]) * tau[tier]`) in `fm_apply_shifters()` (`09_family_calibrate.R:140`) and scale the Newton step in `:323` by `nbar_mkt`, matching CBO's per-member shifter structure (`08_family_utility.R:34-35`). That restores exact gauge invariance for `tau` across family sizes.

## 2. Two cheap verification checks (Programmer, no new policy design)

1. **Read `cal$tau` and fix Read 1 (no solves, ~1-2 min).** From `calibrate_baseline()` on `A3`, `A4`, `D3`, `D4`, `A4p`, print `S$cal$tau` and `F$cal$tau`. Re-run Read 1 restricted strictly to `obs == "MKT"` (singles) and observed-MKT family members, comparing `d_delta` against full base-utility change `dV0 = -dC - dE[OOP] - (rho/2) dVar[OOP]` (so CSR OOP/variance losses enter) plus the `d_tau` offset.
   - **Pre-stated prediction:** `F$cal$tau[c("B", "G")]` drops roughly `-$1,200` to `-$2,200` in `A3 -> A4p` and `A3 -> A4` (and `S$cal$tau[c("B", "G")]` drops roughly `-$250` to `-$350`). Accounting for `d_tau` and CSR OOP/variance on actual observed MKT enrollees explains most of the "60% unexplained" shifter rise in `step2b_oep_trim_decomp_results.md:80`.
2. **Gauge-invariance smoke test (1 scratch solve on `A3`).** On `v5_notrim + p4`, change only `tau <- tau - tau[["S"]]` (`09_family_calibrate.R:324`) to `tau <- tau - tau[["B"]]`. If `A3`'s `dESI`, `offers_lost`, or `dPTC` moves beyond numerical tolerance (`1e-7`), non-invariance of family `tau` is confirmed directly on the untrimmed base.

## 3. Three smaller flags for Steps 3-4

- **`D3 -> D4` (`cells_on_proj_income = FALSE`) is not a clean cell-reassignment holdout.** While `D3 -> D4` kept 100% of the offers gap (`+1.27M`), it cut the `dPTC` gap by 31% (`+$8.19B` to `+$5.61B`), cut the net-federal gap by 58% (`+$5.11B` to `+$2.16B`), deepened `dphi` by `-1.07` pts (`-5.08%` to `-6.15%`), and flipped the descriptive stayer credit term negative (`-$0.24B` vs. `+$1.22B`, `step2b_scorecard.csv:2-3, 6-7`). Annual-income cells leak base MKT probability onto high-annual-income non-enrollees (`base_mkt_gt400_pct` rises `10.7%` to `13.1%` in `D3`), shifting `R0` (`1.044` to `1.060`) and `csr_load` (`0.315` to `0.295`). Worth noting in the Step 2b record so `D3/D4` is not cited as a pure holdout.
- **Single scalar `kappa` across firm sizes (`11_employer_offers.R:38, 230`).** Under `A3` (`p4` `firm_avg`), large firms (`1000+`, `52.9M` holders) account for `0.86M` of `2.73M` offers lost (31%, drop rate `1.6%`), vs. `1.31M` for `<100` (`24.5M` holders, `5.3%`, `step2b_holders_by_band.csv:11-13`). When re-examining `kappa` under `p4` before Step 4, check implied offer elasticities separately by firm size (`<100`, `100-999`, `1000+`) against Gruber and Lettau (2004), where large-firm elasticity is near zero; CBO uses three firm-size slopes (`11_employer_offers.R:38-39`).
- **Stale Step 4 wording in `PROJECT_STATE.md:58`.** Line 57 updates Step 3 to `v4` headline plus `v5_notrim` sensitivity, while line 58 still says Step 4 runs "on unified `v5`/`p4`." Update line 58 to match D70 (`v4` headline, `v5_notrim` sensitivity) and gate `p4` promotion on the Step 4 `kappa` elasticity audit.
