# v0.3.5 Round 2: Answering "Why not now?" (Claude Opus 5.5, `v035-opus`)

Date: 2026-12-19. Read-only; no R run. The algebra is mine and was checked by hand. Data marked **pull** are not on disk.

## 1. Why not now: the actual bottleneck

The literature gap is real, and we can close most of it now. My R0/R1 "defer" lumped two different claims together.

- **The literature finding is about speed.** Post-ACA studies (Blavin 2015; Abraham et al. 2016; Vistnes et al. 2017) show offer *stocks* barely moving over 1–3 years after a large outside-option shock. That evidence is about speed. It does not establish a smaller *long-run* response.
- **PROMPT's error is presentational as much as behavioral.** v0.3 takes AFG's cross-sectional elasticity, a long-run sorting response, and books all of it in the first scored year. Every policy score is effectively labeled "2026" while carrying a stationary-state employer response.
- **The long run is not identifiable, and we should not touch it.** Moving it requires an outside-option wedge (γ_out) or a permanent switching cost that changes the stationary stock. No public data separate either from AFG's κ. Any value would be a tuned number.
- **The speed is identifiable, but only under one restriction.** Public data give the stock (P0 by size and firm age, I.A.2 on disk) and, for small establishments, one-year gross flows: drop rate d0 and add rate a0 (Vistnes 2017, **pull**). These flows come from a *stable* environment. Three stories fit them equally well, and they imply different speeds:
  - (i) state dependence (switching costs), which gives slow response;
  - (ii) persistent firm heterogeneity plus transitory noise, which gives immediate response;
  - (iii) survey measurement error in MEPS-IC panel status, under which true adjustment is slower than measured churn.

No public panel follows firms by size across a *known* outside-option shock. That is the exact bottleneck, not caution.

## 2. Mechanisms we could build now (assuming Mike authorizes the pulls)

**M1. Markov switching logit pinned by churn: buildable.** Per size cell s, annual add and keep probabilities at policy shock Δ (WTP dollars) are:

`A(Δ) = Λ(α − C_add + κΔ)`, `K(Δ) = 1 − d(Δ) = Λ(α + C_drop + κΔ)`, entrants (firms under 2 years old, share δ from BDS) offer at `E(Δ) = Λ(α + κΔ)`.

The offer stock then evolves as:

`P_{t+1} = (1−δ)[P_t K + (1−P_t) A] + δE`

and converges to the steady state `P* = [(1−δ)A + δE] / [1 − (1−δ)(K − A)]`.

Results:
- **Identification.** At Δ = 0, d0 and a0 pin `α + C_drop = logit(1−d0)` and `α − C_add = logit(a0)`. Only these two thresholds are identified. **The asymmetry C_drop vs C_add is not identified, and it does not matter**: every policy response depends on the two thresholds alone. Stationarity, `a0/(a0+d0)` against the observed P0 by size, gives one over-identifying check.
- **Long-run calibration.** Ignoring δ, `dP*/dΔ = κ_dyn · P*(1−P*) · (2 − a0 − d0)`. Matching AFG's long-run elasticity gives `κ_dyn = κ_static / (2 − a0 − d0)`. The steady state stays exactly v0.3's AFG response.
- **Speed.** The response gap closes geometrically at `λ_s = 1 − (1−δ_s)(1 − a0_s − d0_s)` per year. The year-1 share of the long-run net response is λ_s, and after t years it is `φ_t = 1 − (1−λ_s)^t`.
- **Worked number for small firms** (Vistnes ≤50: d0 = 14.6%, a0 = 5.5% per the html, **unverified**; BDS δ_lt25 = 5.47%): λ ≈ 1 − 0.945 × 0.799 = 0.245. That gives φ_1 = 0.25, φ_3 = 0.57, φ_10 = 0.94, and a 10-year average φ of about 0.71.
- **Stationarity check.** `a0/(a0+d0)` = 0.274 against I.A.2 <50 = 32.1% (2025). Same order, but different vintages.

**M2. HISIM2 conditional disturbance with asymmetric C, waived for firms under 2 years: collapses into M1.** HISIM2's deterministic version has zero baseline churn, so C is identified by nothing. Once transitory shocks are added to generate churn, it becomes M1. The firm-age waiver is M1's δE term.

Craig's $3,020 can serve only as an **ex post plausibility check**: `(logit(1−d0) − logit(a0)) / κ_dyn` = 4.61 / (3.19e-4 / 1.80) ≈ $26k per worker of band width, which is about $13k per side. That is roughly 3–4x Craig's figure in 2026 dollars. It suggests that not all churn is switching-cost-limited adjustment, so M1's point estimate is suspect in both directions.

**M3. Outside-option backcast inside v0.3.5: feasible as falsification only.**
- **Pull:** MEPS-IC Series II state × size offer rates, 2012–2019.
- Run `p3_switch_a()` with signs reversed to get the predicted ESI-offer path from staggered Medicaid expansion (2014, 2015–16, 2019+). Compare it to an event study of offer rates.
- Power is low: expansion shocks hit workers under 138% FPL, and frictionless and M1 both predict small effects. The test can reject gross overprediction but cannot pick λ.
- A national 2014 ACA bundle backcast is confounded by the mandate, the firewall and premium trends. Keep it for v0.4.

**M4. Other mechanisms.**
- **Firm-age gradient (on disk, the best new moment).** I.A.2 offer rates rise with firm age within size. For firms under 10 employees: 13.6% (<5 years), 21.3% (5–9), 22.0% (10–19), 33.5% (20+). For 25–99: 60.4, 67.9, 72.1, 80.4%. Under M1 with λ ≈ 0.25, cohorts aged 10–19 and 20+ should differ by under 1 pp. They differ by 11.5 pp at <10. So homogeneous M1 **fails this check** unless survivor selection or founding-era cohort effects explain the gap, and cohort persistence would itself mean slower adjustment. Use it as a preregistered over-identification test, not a fit.
- **Pre/post-ACA P0 (2008–10 pull).** Long-run logit curvature, not friction. Keep it out.
- **Contract-cycle hazard.** Union data are missing for about 83% of synthetic-firm workers (code inventory). Not buildable.

## 3. Recommended v0.3.5 ESI-friction blueprint

**Mechanism: a dated employer adjustment path. The long run is unchanged; the speed comes from churn; frictionless is always shown as the bound.**

Equations, applied to the existing static outputs. No change to AFG κ, Tier 1 or household calibration:
- `P*_{i,t}` = v0.3 static long-run probability under the year-t schedule (`11_employer_offers.R` as is).
- `P_{i,t} = P_{i,t−1} + λ_s (P*_{i,t} − P_{i,t−1})`, with `P_{i,0} = P0_i`.
- Holder drops `d_{i,t} = 1 − P_{i,t}/P0_i` and gains `g_{i,t}` from the same recursion. The premium loop is re-solved each year in `13_projection.R`.
- `λ_s = 1 − (1 − δ_s)(1 − a0_s − d0_s)`, preregistered before any score. Where a size class has no published churn, **λ_s = 1 (frictionless)**. Small-firm churn is never imported into large firms.
- Temporary policies in the path arm: set `offer_temp_mult = 1`. The recursion already attenuates, and keeping both double-counts. The locked static arm keeps 0.31–0.41.

**What changes.**
- *One-year score:* the v0.3 static result is relabeled **"long-run."** The new "policy year t" result uses φ_t. For small firms the year-1 ESI loss is about 25% of v0.3's; large firms are unchanged unless their churn is published.
- *10-year path:* about 71% of long-run on average for small firms. Comparisons with CBO (a 10-year average) use **only** the 10-year average of the path.

**Exact pulls.**
1. Vistnes et al. (2017, *Health Affairs* 36(9)) and Abraham, Royalty & Drake (2016, *Health Affairs* 35(11)): drop and add rates by size class, establishment universe, and the treatment of deaths.
2. Any AHRQ MEPS-IC longitudinal brief with size breakdowns for 100+ firms.
3. Census BDS API: firm death and entry rates by size × age, replacing the hard-coded values in `00_params.R:224-225` and adding provenance.
4. MEPS-IC Series I national I.A.2 by size, 2008–2019, for the ACA-period stock path.
5. MEPS-IC Series II state × size, 2012–2019, for M3.
6. AFG CES-WP-14-01, to confirm its logit average-marginal-effect estimand.

**Firewall guardrails.**
- λ_s is computed only from published churn and BDS, and locked in the preregistration.
- The v0.3 static arm reproduces bit-identically.
- The frictionless arm is published beside every path.
- Two over-identification tests, reported pass or fail and never tuned: stationarity against P0, and the firm-age profile.
- The M3 event study is reported, not tuned.
- No λ is chosen against CBO, Urban, RAND or Tier 2.
- Preregistered directions: year-t ESI losses fall; PO and ePTC year-1 insured rise, so PO moves further above Urban/RAND.

**The top scientific risk Mike must accept.** λ is identified only by assuming that measured gross churn is homogeneous, switching-cost-limited adjustment. The firm-age profile already contradicts that at λ ≈ 0.25, and the Craig check says the implied switching cost is 3–4x the only published firm-side figure. The path is a disciplined, sourced scenario for speed, not an estimate of it. If churn is mostly noise, true friction is greater. If it is heterogeneity, there is less. The long run stays as frictionless as AFG makes it.

If Mike's real view is that the *long-run* drop is too large, no public evidence currently supports moving it, and v0.3.5 should say so plainly.
