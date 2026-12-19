# PROMPT Core v0.3 Independent Referee Log (`docs/v03_referee_log.md`)

Tracks all review rounds, accepted amendments, and any disagreements with independent referees:
- **Referee 1 (Claude Opus 5.5, Herdr tab `t5w`)**
- **Referee 2 (Codex Astra GPT-6.3, Herdr tab `t5y`)**

---

## Round 0 & Round 1: Phase 0 Sources & Phase 1 Preregistration (`docs/prereg_v03.md`)

### Early Red Flags from Claude Opus 5.5 (`t5w`, pre-Phase 1)
1. **Lock offer bug-vs-tension rule BEFORE running `offers = "none"` diagnostics; strike "moves toward CBO" as a bug criterion.** -> **ACCEPTED.** Locked rule in `prereg_v03.md` Section 2 before running any `offers = "none"` policy run.
2. **Tebaldi linear-in-premium $\alpha$ vs. PROMPT $\beta/c$.** -> **ACCEPTED.** Matched $\alpha(\text{fpl})$ slope directly instead of mapping small $\alpha^1$ to $\eta \approx 0$.
3. **Extrapolation cap above 400% FPL.** -> **ACCEPTED.** Set `beta_fpl_hi = 400` Primary, `600` sensitivity.
4. **Saltzman (2019) held-out conflict & single primary $\mu$ source.** -> **ACCEPTED.** Named Saltzman (2019) as single primary $\mu = 0.35$ source and retired Saltzman from held-out checks.
5. **PO solver inertness.** -> **ACCEPTED.** Gated `po_solver = "anderson"` behind explicit switch (`"damped"` default).
6. **Step-by-step attribution ladder.** -> **ACCEPTED.** Built 6-rung ladder (Rungs 0, 1, 2, 3a, 3b, 3c).
7. **Exact KFF/MEPS definitions.** -> **ACCEPTED.** Specified exact samples, years, and variables.
8. **$\eta$-knot correlation diagnostic.** -> **ACCEPTED.** Reported full 8x8 correlation matrix from $(J^T J)^{-1}$.

### Phase 1 Verdicts & Amendments
- **Claude Opus 5.5 (`t5w`):** `APPROVE WITH CHANGES` (3 blocking items + 7 required amendments).
- **Codex Astra (`t5y`):** `APPROVE WITH CHANGES` (5 structured items + visual KFF Figure 7.41 check).

| # | Source | Item | Disposition | Details |
|---|---|---|---|---|
| R1.1 | Claude (Blocking #1) | Public-sector employers (`private == FALSE`, 18.4M offer holders) drop ESI using private-sector AFG elasticities and CPS `P0 = 0.847` (`1 - P0` 4.3x larger than private `1000+`). | **ACCEPTED (pending owner confirmation)** | Added inert-by-default `offer_public_freeze = TRUE` on its own attribution rung (**Rung 3c**); `FALSE` kept as Rung 3b & sensitivity for morning owner review. |
| R1.2 | Claude (Blocking #2) + Codex | `beta_fpl_hi = 400` Primary (600 sensitivity) AND `beta_fpl_lo = 138`; clamping annual `fpl` at 400 clips 18% of Tebaldi's `fpl_proj` top bin. | **ACCEPTED** | Switched income argument to fixed baseline `fpl_proj_base` (0% clamped in Tebaldi universe, invariant across offer states) with `[138, 400]` Primary and `600` sensitivity. |
| R1.3 | Claude (Blocking #3, F(1)) + Codex | KFF EHBS 2026 Figure 7.9 `$1,733` all-worker deductible; Figure 7.41 visually verified `$4,573` MOOP; single `1.05` growth understates 2026 worker contributions (`+16.1%` single `$1,672`, `+9.1%` family `$7,471`); `test_ledger.R:43` hard-coded `1.06`. | **ACCEPTED (Phase 2 follow-up)** | Updated `esi_plan = (1733, 0.20, 4573)`; added inert-by-default `esi_contrib_growth_2026 = c(single = 1672/1440, family = 7471/6850)` in `00_params.R`, `18_esi_contrib.R`, and `18_ledger.R` (keeping `esi_prem_growth_2026 = 1.050` for totals); updated `test_ledger.R:43` to read `prm$esi_prem_growth_2026`. |
| R1.4 | Claude + Codex | Reword AFG `holders_drop` justification (estimand alignment, not unqualified Bayes identity); report observed vs. expected offers by size bin, 7.7M unmatched holders, symmetry check, and corrected all-worker sensitivity + synthetic unit test. | **ACCEPTED** | Updated `v03_sources.md` Section 2 and `prereg_v03.md` Section 2.2. |
| R1.5 | Claude + Codex | Match Tebaldi income-slope target estimand identically (age-FE WLS log-log projection of published $\alpha_t(a, f)$ on PROMPT's fixed baseline Tebaldi universe across 2014-2017); divide family HIU shock by `0.120 * n_mkt`. | **ACCEPTED** | Computed exact matched target `-0.05803` (SE `0.05834`) on PROMPT's frozen baseline Tebaldi universe; recorded equal-year local elasticity `-0.02873` (`SE 0.0494`) as descriptive cross-check. |
| R1.6 | Claude + Codex | Exact Wharton WP (June 2018) Table 12 Saltzman $\lambda$ values (`CA: 0.308/0.363/0.328`, `WA: 0.356/0.564/0.405`, 4 non-inertia mean `0.34925 -> 0.35`); disclose structural transfer; use sensitivity bracket `{0.31, 0.35, 0.405, 0.50}`. | **ACCEPTED** | Updated `v03_sources.md` Section 3.1 and `prereg_v03.md` Sections 4 & 6.3. |
| R1.7 | Codex + Claude | Provide reproducible MEPS script (`meps_medicaid_oop_share.R`) specifying `MCD..X` edited indicators and `PERWT > 0`; reconcile family 3-band thin cells (`hu$head_age`). | **ACCEPTED** | Added `choice_model/data_build/meps_medicaid_oop_share.R` and reconciled family 3-band counts (`OFF 26/40 -> 6/15`, `MCD_elig 9/40 -> 3/15`, `MCD_rep 9/40 -> 0/15`). |
| R1.8 | Claude + Codex | Add Rung 0b (v0.2.5 + AFG `holders_drop` only); separate Rung 3 into `3a` (+ $\eta$), `3b` (+ AFG `holders_drop`), `3c` (+ `offer_public_freeze`); disclose `fpl_proj_base` vs. annual `fpl` log-beta difference; treat correlations as diagnostic only; test PO Anderson solver against `inner_maxit = 500`; update low-income expected directions (`<=138% FPL` $\beta$ down ~28%). | **ACCEPTED** | Updated `prereg_v03.md` Sections 5, 6, 7 and `20_v03_fit.R` (`R0b_v025_holders_drop`, `fpl_proj_vs_annual_beta_diag.csv`, `afg_kappa_modes.csv`). |

### Unresolved Disagreements & Pending Owner Confirmations (Phase 1 / Phase 2)
- **Unresolved referee disagreements:** None. All blocking items (including Claude F(1) `esi_contrib_growth_2026`) were implemented before running Phase 3 fits.
- **Pending owner confirmation (morning review):**
  1. `offer_public_freeze = TRUE` as primary (Rung 3c) vs. `FALSE` (Rung 3b sensitivity): both are reported side-by-side in `ladder.csv` and `sensitivities.csv`.
  2. Local archival PDFs of Saltzman (2019 JHE) and KFF EHBS 2026 (`references/external/`): check whether direct downloads succeed before lock or flag for manual archiving.
