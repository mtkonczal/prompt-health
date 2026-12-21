# v0.3.5 Round 0: Independent Memo (Claude Opus 5.5, `v035-opus`)

Date: 2026-12-19. Read-only on repo; no R was run. Every number below is either read from a file on disk (path given), computed by hand from on-disk values (arithmetic shown), or marked **unverified**. I did not read `r0_codex.md` or `r0_conductor.md`.

## Bottom line

1. `esi_research.html` correctly identifies the omitted §4980H mandate, the unmatched-holder defect, and the pooled AFG 500+ problem. It misreads how PROMPT's logit works in three places that matter for design: what κ means, what P0 does to drop rates, and what an explicit mandate term would change.
2. With κ re-solved to AFG, **first-order offer drops are invariant to the level of P0**. P0 changes move *gains* (two-way offers) and the *distribution* of drops, not the headline drop rate. Several html proposals therefore will not do what the html says.
3. I found two code-level facts the html missed: P0 comes from MEPS-IC Table **I.A.2 (establishment-weighted)** rather than an employee-weighted rate, and unmatched holders get a **CPS-cell P0 (~0.61) and an undiluted own ΔW** rather than a coworker average. The second fact explains most of their 4x drop rate.
4. Recommendation (strong): v0.3.5 should be an **offer-side estimand-hygiene release with no household Tier 1 refit** (Package A below). Defer every household-utility change and every firm-friction parameter to v0.4. Reject γ_out and the Craig/Handel switching-cost imports.

---

## Part 1. Critical audit of `esi_research.html`

### 1.1 Claims verified against code and files

| Claim | Verdict | Evidence |
|---|---|---|
| Offer update is `P1 = Λ(Λ⁻¹(P0) + κ·ΔW̄)`, `d = max(0, 1 − P1/P0)` | Correct | `11_employer_offers.R:448-449` |
| No §4980H anywhere in PROMPT | Correct | `grep -i 4980\|mandate` over `choice_model/R`, `config`: no hits. HISIM2 has it (`hisim2_spec/02_employer_offers.md` §3.4, incl. `pct_er_respond_mandate`) |
| HISIM2 drop/start/plan switching costs, waived for firm age ≤1 | Correct | spec §3.5 |
| 42.92M holders at 1000+, 55.4% of matched private | Correct | `afg_holders_diag.csv`: 42.917 / 77.47 |
| Urban HIPSM Table 12 (−1.16 … −0.047; 1000+ "assumed very small") | Correct | `references/external/urban_hipsm/2020-12_...pdf`, p. 45. Caveat: the table sits in the household-choice section; confirm it is an *offer* elasticity before citing it as one |
| CBO 19224 Table 3 (−1.14, −0.38, −0.15, 0) and the "one-quarter to one-half" outside-option factor | Numbers correct, interpretation wrong (see E7) | `references/text_extracts/2007-10_19224_...txt:940-1060` |
| Tebaldi row 4 values and "1% of all Silver premiums (varies by age-income-region-year)" | Correct; this is the **net** premium, which `21_v03_heldout.R:58-60` matches | Tebaldi PDF p. 603-604 |
| Nested-logit own derivative `∂lnP_S/∂V_S = β[(1/μ)(1−P_S|M) + P_S|M(1−P_M)]` | Correct (I re-derived it) | |
| `21_v03_heldout.R:60` shocks full `SM1S/SM2S` cost incl. worker ESI | Correct | line 60 `f_charge[, silver_f] <- 0.01 * base$fp$C[, silver_f]` |
| `un_w_kappa` (0.05423, 0.003105), binary `budget_frac = 0.30`, `generosity = FALSE` | Correct | `00_params.R:92,101,263`; `04_utility.R:271` |
| Family log utility: √n cancels, shifters scale with n | Correct as arithmetic; it is a HISIM2 structural choice, not a bug | `08_family_utility.R:247` |
| MediKids dual shifter anchored to imputed 4.54M vs 1.51M reported, "no behavioral content" | Correct | `base_file/v5_dual_decisions.md:8,24` |
| Employer OASDI cap not modeled in ledger | Correct | `18_ledger.R:34,303` (note `esi_passthrough_oasdi_cap = TRUE` already caps the *wage* side, `18_esi_contrib.R:177-186`) |
| Pass-through does not recompute Medicaid eligibility | Correct | `18_esi_contrib.R:172` |

### 1.2 Errors and overreach

**E1. κ is misread.** The html says κ = (3.19, 6.23, 3.57)e-4 makes "a 100–999 firm nearly twice as responsive per dollar of WTP as a <25 firm." κ is a logit index coefficient. The probability response per dollar is κ·P0·(1−P0). At the cell means in `afg_holders_diag.csv`:

| Cell | κ | P0 | κ·P0·(1−P0) per $ |
|---|---:|---:|---:|
| lt25 | 3.19e-4 | 0.441 | 7.9e-5 |
| 25–99 | 3.19e-4 | 0.845 | 4.2e-5 |
| 100–999 | 6.23e-4 | 0.957 | 2.6e-5 |
| 1000+ | 3.57e-4 | 0.966 | 1.2e-5 |

Responsiveness is monotone decreasing in firm size. The "inverted κ profile" is an artifact of P0, not a behavioral anomaly. Option B's constraint κ1000+ ≤ κ100–999 already holds (3.57 < 6.23), so it is vacuous.

**E2. P0 does not move first-order drops.** For small shocks, `d ≈ κ(1−P0)|ΔW̄|`. κ is solved so that `κ(1−P0)ΔW̄_AFG` hits AFG's target. So for a policy shock the drop is `ε_AFG · 0.1 · ΔW̄_pol / ΔW̄_AFG`, whatever the P0 level. The html's claim that P0 miscalibration "interacts multiplicatively with AFG's −0.1227 target" is wrong at first order. P0 matters through (a) gains for non-holders, `g ≈ κ·P0·ΔW̄`, which scale with the re-solved κ; (b) the within-cell covariance of (1−P0_i) with the policy-to-AFG signal ratio; and (c) nonlinearity for large shocks. Raising 1000+ P0 from 0.966 to 0.99 multiplies κ by about 0.0343/0.01 = **3.4x** at first order (the html's 4.4x and 15.68e-4 are **unverified**, not on disk). Drops would barely change; **large-firm gains would roughly triple**. That matters for any policy that raises ESI's value (P.L. 119-21, credit expiration).

**E3. The P0 source is misdiagnosed.** The html blames SUSB/MEPS-IC blending for mean P0 = 0.9657 at 1000+. The actual cause is `build_synthetic_firms.R:104`, which reads MEPS-IC **Table I.A.2, percent of establishments that offer** (1000+: 96.6%, lt10: 23.8%; `data/raw/meps_ic_2025_2026-12-09/offer_margins.csv`). AFG weight establishments by employment, and each synthetic firm is a worker's employer. The consistent margin is the employee-weighted share of workers at offering establishments (MEPS-IC Table I.B.2). **I.B.2 is not on disk.**

**E4. The 98.15M vs 84.53M gap is a concept mismatch, not a calibration error.** `sum(w·P0)` counts workers at offering establishments. The "observed" side is `NOW_OWNGRP == 1 | ESICOULD == 1` (`build_synthetic_firms.R:23`), which is worker *eligibility*. The gap has opposite signs by size: lt25 expected 7.72M vs observed 9.53M (P0 too low), 1000+ 54.67M vs 46.61M (eligibility < offer). "Aligning" P0 to CPS offers would be a category error. The right check is `Σ w · P0_emp · elig_rate_size ≈ CPS eligibles`, using MEPS-IC's eligibility-at-offering-establishments rate.

**E5. An explicit §4980H term with P0 pinned to post-ACA data changes nothing at first order.** P0 is calibrated to 2025 MEPS-IC, which already embeds the mandate. Adding the penalty to the index and recalibrating the intercept leaves `κ(1−P0)` and therefore drops unchanged. Option A's "endogenous attenuation" works *only* through logit curvature, if κ is solved at a pre-ACA P0. That curvature is observable directly from MEPS-IC offer rates in AFG's own 2008–2010 sample, with no penalty dollars and no ρ.

The html's "full statutory weight" is also internally inconsistent with AFG κ. Take a 300-employee firm: 3,340 × 270/300 / (1 − 0.258) ≈ $4,050 pre-tax per worker, × κ_100–999 6.23e-4 ≈ **2.5 logit units**. Backing that out of P0 = 0.957 implies a pre-mandate offer rate near 0.64 for 100–999 firms. Pre-ACA MEPS-IC rates for that size were far higher (exact 2008–10 value **unverified**, not on disk). Either perceived compliance ρ is well below 1, or the "penalty dollar = WTP dollar" assumption fails. That is a testable restriction (see Package A, item A5), not a free parameter to pick.

**E6. Switching-cost anchors are the wrong estimand.** Craig (2021) measures *employer carrier-switching* cost conditional on keeping ESI, in Massachusetts, in an unpublished job-market paper. Calling it a "lower bound" on the cost of terminating ESI is a non sequitur: termination also saves the premium, and carrier switching costs include network disruption that dropping does not share. Handel (2013) is *employee* plan inertia, not a firm cost. Importing either as C_drop violates Rule 1a. The Vistnes et al. churn figure (14.6% of small offerers dropping in one year) points toward large idiosyncratic shocks for small firms, not large adjustment costs.

**E7. γ_out misreads CBO 19224.** CBO's "one-quarter to one-half" is a cross-price elasticity in *premium-percent* space, from an elasticity-based model with no utility. In PROMPT, ΔW is a compensating variation, so imperfect substitution between ESI and nongroup coverage is already inside ΔW. Multiplying CV by 0.25–0.50 double-counts. The html half-concedes this. No identified estimate exists. Reject.

**E8. "Post-ACA stability refutes frictionless dumping" overreaches.** The 2014–2016 studies estimate *net* effects of a bundle: subsidies, the firewall, the individual mandate, the employer mandate (2015–16), and Cadillac-tax anticipation. They do not identify κ or γ_out. Lennon's +4.5 pp is a mandate effect at 50–249 firms. Most important, PROMPT has never been run on a 2014 ACA employer backcast, so nobody has shown that PROMPT's frictionless model contradicts this evidence.

**E9. The 1000+ "near zero" evidence is mostly assumption.** Gruber–Lettau found it non-estimable (per the html; **unverified**, paper not on disk). CBO 19224 and Urban HIPSM *assume* zero or "very small" (verified wording above). AFG's own 500+ 95% CI excludes zero. A κ1000+ = 0 arm contradicts a matched Tier 1 input and can only be a sensitivity. Anchoring to CBO/Urban's assumed values would import outside-model assumptions, which is firewall-adjacent.

**E10. The Tebaldi row 4 diagnosis is mis-framed.**
- η is Tebaldi's own S2/S3 income gradient. The row-4 miss shows that PROMPT's 3-tier nest gives too little Silver↔Bronze/Gold substitution (P_S|MKT too high), not that "η distorts."
- Multi-insurer differentiation does not directly create row-4 substitution, because the shock raises *all* Silver plans together. In Tebaldi's model, Silver substitutes toward Bronze/Gold mainly through heterogeneity in taste for AV and in price sensitivity.
- Fixing `SM1S/SM2S` removes an extra ESI shock and will likely make PROMPT's response weaker or unchanged. Preregister that direction.

**E11. The $0-premium anchor is the wrong estimand.** Drake et al. (2022) estimate *coverage duration in days* from billing and non-effectuation frictions. That is an attrition estimand, not a static utility discontinuity in a choice logit. Targeting the 2018 Bronze sign is also a seen Tier 2 miss.

**E12. >400% FPL β.** Re-anchoring above-400% sensitivity to Saltzman Table 5 reuses the μ source and is motivated by the seen >400% cliff miss. It is a household Tier 1 change, so it belongs in v0.4 if anywhere.

### 1.3 Citation status

On disk and checked: Tebaldi (2025) and appendix, CBO 19224, Urban HIPSM 2020, HISIM2 spec, KFF EHBS 2026, MEPS-IC 2025 I.A.1/I.A.2/I.B.1.

**Not on disk (unverified):**
- AFG 2014 itself (point estimates match `calibration_and_evidence.md`; the SEs and CIs cannot be checked)
- Gruber–Lettau 2004, Lennon 2021, Sommers et al. 2018, Vistnes et al. 2017, Abraham et al. 2016, Blavin et al. 2015
- Craig 2021, Handel 2013, Drake et al. (NBER w35955; 2022 RD), McIntyre et al. 2021
- Meiselbach–Abraham 2023 and "CES-WP-26-64", Semprini 2023, DOL EBSA 2026
- Rev. Proc. 2025-26 and 2026-22, Hanson 2024, Wakely 2026, the RAND/Paragon price ratio

Specific red flags:
- "Lennon (2021), *Southern Economic Journal* 91": volume 91 is a 2024–25 volume, so the year or volume is wrong.
- The html's model-output numbers (−0.109 implied 1000+ elasticity; 0.104–0.113M 1000+ lost offers; "47.7% of MKT in CSR bands"; the β ratios by FPL) are not on disk. My first-order check from `afg_holders_diag.csv` gives 3.57e-4 × 0.0343 × 783 / 0.1 ≈ −0.096 at 1000+, which is consistent with −0.109 once within-cell heterogeneity is included.

---

## Part 2. Employer friction and large-firm ESI architecture

### 2.1 Code facts that drive the design

**F1. The unmatched-holder mechanism.** `eo_firm_changes()` (`11_employer_offers.R:404-419`) replaces ΔW with the coworker average **only for matched workers**. Unmatched holders keep their own undiluted ΔW. `eo_firm_rates()` (`:433-441`) leaves them with the CPS-cell P0 from `eo_holders()` (`:360-372`). For NOEMP outside 1–6, that cell falls to the "all" rate among wage workers. Their κ also defaults to lt25.

`offers_lost_4way_split.csv` gives:

| Group | Mean P0 | 1−P0 | Mean d |
|---|---:|---:|---:|
| Unmatched other (COW 0/6–8) | 0.608 | 0.392 | 0.0905 |
| Matched private | 0.891 | 0.109 | 0.0219 |

The (1−P0) ratio is 3.6x and the d ratio is 4.1x. **Most of the 4x excess is a P0-assignment artifact. Undiluted ΔW accounts for the rest.**

**F2. Who the unmatched holders are** (`unmatched_other_holders_profile.csv`):

| Group | Holders | Lost offers | Drop rate |
|---|---:|---:|---:|
| COW 0 (retired, NILF, disabled, other) | ≈3.5M | ≈0.23M | ≈6.6% |
| Self-employed COW 6/7 | ≈2.0M | ≈0.27M | 12–15% |
| of which COW 6, PEMLR 1 (mean wage $180k) | | | 12.3% |
| of which COW 7, PEMLR 1 (mean wage $4.7k) | | | 14.8% |

The self-employed drop at about 6x the matched-private rate. V10 calls them "defensible." I disagree: MEPS-IC (AFG's sample) covers establishments with employees, so applying AFG κ to sole proprietors is out of the estimand's sample.

**F3. Household Tier 1 does not depend on offers.** `tier1_household.R` contains no offer terms, and `20_v03_fit.R` solves κ after the household fit. Offer-side changes therefore need only a κ re-solve. Unmatched-holder changes do not even need that, because the AFG moment uses matched private holders only (`tier1_v03.R:244-266`).

### 2.2 Evaluation of the options

| Option | Identified anchor? | Effect in PROMPT's logit | Verdict |
|---|---|---|---|
| Unmatched retired/NILF (COW 0) | Structural: no active employer decision (retiree, COBRA) | −≈0.2M lost offers on ePTC | **IN** (freeze; sensitivity at matched-private mean d) |
| Unmatched private COW 4/5 (1.87M) | Structural: assign the cell-mean coworker ΔW̄ and the firm-rule P0 | Small | **IN** |
| Self-employed COW 6/7 | None; outside AFG's sample | −up to 0.27M | **Owner decision** (Q1) |
| P0 from I.A.2 → I.B.2 (employee-weighted) | Public MEPS-IC table; matches AFG's weighting | Drops ≈ unchanged; gains ↑; κ ↑ | **IN** (needs I.B.2 download) |
| AFG moment at 2008–10 P0 ("vintage") | Rule 1a reading of AFG's sample period; public MEPS-IC | Drops and gains × (1−P0_2025)/(1−P0_2009) at sizes where offer rates rose | **IN as a separate rung; headline status is the owner's call** (Q2). Functional-form driven |
| Explicit §4980H(a)/(b), ρ from Lennon | Statute + one DiD (SE 0.017) | Zero first-order with P0 pinned; only for policies that change the mandate | **Diagnostic only in v0.3.5**: report the ρ implied by κ × statute vs Lennon. Scoring use → v0.4 |
| 500+ split (SUSB) + monotonicity | One moment, two parameters; the restriction already holds | None | **Reject** as calibration |
| Single-κ (Option C) | 3 moments, 1 parameter | Would weaken the exact AFG match | **Reject** as calibration; a 2-df over-ID diagnostic is optional |
| κ1000+ at AFG CI bounds and κ1000+ = 0 | AFG CI; G-L non-estimability | Bracket | **IN as reported sensitivity**, never selected |
| γ_out | None (E7) | Scales all outside-option drops | **Reject** |
| Asymmetric C_drop > C_add | No firm-level dollar estimate (E6) | Static: shifts the incumbents' index. With P0 pinned and no conditional draws it is a disguised κ cut | **Defer v0.4** |
| Calvo λ_s | None; a BDS exit rate is not a review hazard | Transition only; steady state unchanged | **Defer v0.4** (pair with the transition layer) |
| Bellman / option value | r and δ sourced; p_rev, F_drop not | Generalizes `offer_temp_mult` | **Defer v0.4+** |

**Steady state vs transition.** Only γ_out and C_drop change steady-state drops, and neither has an identified anchor. Calvo λ and option value change only Year-1 and 10-year paths. They belong with `15_transition.R` once a sourced hazard exists. One inconsistency is worth disclosing now: temporary policies get `offer_temp_mult` ≈ 0.31–0.41, while permanent policies get the full long-run drop in year 1.

**The missing test.** PROMPT has no held-out evidence on employer response to *outside-option* shocks. κ comes from an own-price (tax-price) elasticity and is applied to cross-price shocks with γ_out = 1 implied by the CV structure. Before adding *any* friction parameter, v0.4 should preregister a held-out **2014 ACA employer-offer backcast** (MEPS-IC 2013→2015 by size; Blavin 2015; Abraham et al. 2016). Without one, a friction can only be judged by whether it moves scores, which is the search-asymmetry trap.

### 2.3 Packages

**Package A: Estimand hygiene (RECOMMENDED, strong).**
- A1. Freeze COW 0 holders (retired, NILF, disabled).
- A2. Give unmatched COW 4/5 holders the coworker-cell ΔW̄ and the firm-rule P0.
- A3. Self-employed per the owner's ruling.
- A4. Switch P0 to employee-weighted MEPS-IC I.B.2 and re-solve κ; add the eligibility-decomposition check (E4).
- A4b. AFG-vintage P0 rung.
- A5. §4980H consistency diagnostic (implied ρ vs Lennon) with inert plumbing.
- A6. 1000+ bracket as a sensitivity.

No household refit. Expected (to preregister): lost offers fall on ePTC/PO/MBI through A1–A3; drops are roughly unchanged under A4 while gains rise; A4b lowers both at the sizes whose offer rates rose after 2010.

**Package B: Statutory-plus.** A + §4980H in scoring with ρ fit to Lennon + a SUSB 500–999/1000+ split. Not recommended. ρ is weakly identified (one DiD, SE 0.017), it does nothing first-order for any of the six scored policies, and the split adds an unidentified parameter.

**Package C: Dynamic friction.** B + C_drop/C_add, Calvo λ_s, and the option value of waiting. Reject for v0.3.5. For v0.4, only after the ACA-2014 backcast is designed and preregistered.

---

## Part 3. v0.3.5 scope triage

Theme: **offer-side estimand fixes, verified bugs, and new held-out checks. No change to household utility or β.**

| Item | Ruling | Reason |
|---|---|---|
| Unmatched COW 0/6–8 + P0 alignment | **IN** (A1–A4, A4b) | Defects in code; κ-only refit |
| §4980H + 1000+ + non-frictionless ESI | **IN**: diagnostic, inert plumbing, and bracket only. **DEFER** scoring use and all frictions to v0.4 | E5, E6, §2.2 |
| `$0`-premium bonus + plan-count metal differentiation | **DEFER v0.4** | Household utility → β refit; wrong-estimand anchor (E11); plan-count logsums are an IIA artifact |
| Fix `21_v03_heldout.R:60` | **IN** | Measurement fix; preregister "weaker or same" |
| Year-1 auto-renewal inertia | **DEFER v0.4** | Shares its mechanism with $0-premium/billing friction; the Feb effectuation gap is a seen Tier 2 |
| SIPP monthly hours | **DEFER v0.4**; **IN**: estimand audit first | The Arkansas test reports `pct_target_lost` 72.2% while national WR reports 28.7% (`historical_tests.csv`). Confirm the denominator matches Sommers' "~25% of those required to report" before building SIPP |
| MediKids dual stacking + family scaling | **DEFER v0.4** | Touches `fam_ecd_shifter` (base family calibration). Keep the "not credible" flag (Q5) |
| `budget_frac` audit | **DEFER v0.4** | Knots move 5–11% (V13); no sourced replacement exists |
| W19 held-outs: CMS OEP 2025–26 by age band, ACS >400% age share | **IN** | Pure measurement. Drop "Saltzman by age" (Saltzman is the μ source) |
| `mbi_lambda` bracket, orphan tests, `run_projection.R` drift, `fit_uninsured_wealth` provenance | **IN** | Hygiene |
| `18_ledger.R` employer OASDI cap | **IN** | Accounting; preregister a lower payroll offset for high earners |
| P6 `k(fpl)`, R0 narrow-network/generosity | **DEFER v0.4** | Household refit; anchors not on disk |
| P7 dynamic firm module | **DEFER v0.4+** | Gated on the ACA-2014 backcast |
| P8 multi-insurer nesting | **DEFER v0.4+** | Large rebuild |
| P8 minimum-wage pass-through floor | **DEFER v0.4** | Meiselbach–Abraham estimate offers and deductibles, not wage incidence |
| γ_out; Craig/Handel as C_drop; κ1000+ = 0 headline; single-κ calibration; P0 fit to CPS offers | **REJECT** | E1, E4, E6, E7, E9 |

---

## Part 4. Firewall, identification and refit traps

**Refit map.**
- A1–A3, the ledger fix, held-out fixes and W19 checks: no refit. κ is unchanged because the AFG universe is matched private holders.
- A4 and A4b: κ re-solve only (3 AFG moments, exact; the household fit is untouched per F3).
- Anything in household utility triggers the joint β/η refit and is out of scope.

**Attribution ladder (lock before any policy run).**

| Rung | Change |
|---|---|
| L0 | Core v0.3 R3c reproduction (bit-identical) |
| L1 | + ledger OASDI cap |
| L2 | + COW 0 freeze |
| L3 | + COW 4/5 coworker signal |
| L4 | + self-employed ruling |
| L5 | + I.B.2 P0, κ re-solved |
| L6 | + AFG-vintage P0, κ re-solved |

Report L5 and L6 in both orders, since κ interacts. Each rung reports κ, AFG error, eptc_perm/temp, PO, MBI (insured/MKT/ESI/offers lost/gained/net), conservation, and ledger.

**Stop rules.**
- With all switches off: v0.2.5 and v0.3 fixtures MATCH.
- AFG max relative error < 1e-4.
- Conservation < 1e-12 M; ledger residual 0.
- Directions written before running.
- Household Tier 2 backcasts (KFF individual market, >400%, silver loading) move ≤ 0.5 pp. A larger move signals an offer-side bug, because those tests are not offer-driven.
- Hard rule: no rung is added, dropped, reordered or promoted to headline on the basis of CBO/Urban/RAND movement. If PO stays above the Urban/RAND range, report it as a miss.
- **Symmetric defect search:** before running, list every candidate defect that would *raise* drops and audit them with the same effort, for example the lt25 P0 rising under I.B.2 and the gains side.

**Three strongest objections to Package A.**
1. *Search asymmetry, again.* Every A-item lowers ESI losses, and every one was found after the PO/ePTC misses. A referee will see a pattern. Mitigation is procedural only: preregistration, the symmetric defect search, and keeping L6 a sensitivity unless the owner rules otherwise.
2. *Logit curvature does the work.* A4 and A4b act entirely through the logit's (1−P) elasticity scaling. Under a probit or linear-probability link, the vintage attenuation differs. Whether AFG estimated a logit is **unverified** (paper not on disk). If they did not, the "Rule 1a" justification for A4b weakens. A4b also mixes 2009 P0 with 2026 ΔW.
3. *The real problem is untested.* PROMPT applies an own-price κ to cross-price shocks with no held-out test of employer response to outside options. Package A cleans the estimands but leaves the most consequential and least validated assumption (frictionless γ_out = 1) in place. The answer is the ACA-2014 backcast, which v0.3.5 does not deliver.

---

## Part 5. Grilling questions for Mike Konczal

1. **Self-employed holders (≈2.0M, ≈0.27M lost offers on ePTC, drop rates 12–15%, about 6x matched private).** They lie outside AFG's sample. Freeze them, keep them, or give them the matched lt25 mean drop rate? Which one is headline?
2. **AFG-vintage P0 (L6).** Evaluating AFG at 2008–10 offer rates is a Rule 1a reading of the study's sample, but it is logit-curvature driven and moves toward CBO. Headline or sensitivity?
3. **§4980H.** Accept "consistency diagnostic only" in v0.3.5 (does κ × statutory penalty reproduce Lennon's +4.5 pp at some ρ ≤ 1?), with scoring use deferred until a scored policy changes the mandate? If the implied ρ is far below 1, do you read that as low salience or as evidence that κ's dollar scale is wrong?
4. **Release boundary.** Do you agree that v0.3.5 changes no household utility and does no β refit, which pushes $0-premium, inertia, `budget_frac`, `k(fpl)`, SIPP, and MediKids/family scaling to v0.4?
5. **MediKids.** Keep publishing the +21.2M dual-coverage result with a flag, or pull MediKids from the scorecard until v0.4?
6. **v0.4 gate.** Should the held-out ACA-2014 employer-offer backcast be a precondition for *any* firm-friction parameter, even if it costs a release cycle?
