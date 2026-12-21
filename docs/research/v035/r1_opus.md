# v0.3.5 Round 1: Cross-Review (Claude Opus 5.5, `v035-opus`)

Date: 2026-12-19. I read `r0_conductor.md`, `r0_codex.md` and `code_inventory.md`. Read-only; no R run.

## 0. What I concede and what changed

- **My E3 was wrong at 1000+.** MEPS-IC 2025 I.B.2 (employee-weighted) is 96.3% at 1000+, against I.A.2's 96.6% (`code_inventory.md` §1.1, read from `ic25_ia_g.pdf`). The 0.9657 holder mean is about right. The weighting fix matters at <10 (23.8 → 30.9%) and 100–999 (94.2 → 96.4%), not at 1000+. The "1000+ is really 98–99%" story (html; conductor R0 §1.3) is refuted, and with it the case that lifting the 0.98 clip changes 1000+ curvature.
- **Codex's public-option sign point holds.** With `offers = none`, PO insured is +1.98M against +1.47M. Any package that cuts drops pushes PO insured *further above* Urban/RAND. On ePTC it pushes insured from +3.12M toward +3.62M, past CBO's +3.4M, while ESI moves toward CBO. This weakens the "one-way search asymmetry" objection for PO and ePTC insured. Preregister these directions.
- **Three-way agreement already:** E2 invariance (Codex derives the same 3.43x factor); no γ_out; no Craig/Handel C_drop; no fitted ρ; §4980H constant-law cancellation; no household refit; transition/inertia and SIPP to v0.4 (the conductor concedes; BDS, union and SIPP data are missing or unusable per the inventory).

## 1. v0.3.5 employer package (proposed consensus)

| Rung | Change | Headline? | Refit | Preregistered direction |
|---|---|---|---|---|
| E0 | Reproduce R3c and R3b bit-identically | ref | none | identity |
| E1 | Unmatched **COW 0 ∩ PEMLR ∈ {5,6,7}**: P1 = P0, d = 0, gainers guarded both signs (Codex :543–590) | **Yes** | none (AFG universe = matched private) | lost offers −≈0.23M on ePTC; PO insured ↑ |
| E2 | Unmatched **COW 4/5** (1.87M): firm-cell mean ΔW̄ and firm-rule P0 instead of own ΔW and CPS cell | Yes | none | small (≤0.07M) |
| E3 | **COW 6/7**: keep the v0.3 rule; report freeze as an arm | owner (Q3) | none | none in headline |
| E4 | **P0 bridge** by size × hours × wage: workplace (I.B.2) → eligible (I.B.2 × I.B.2.a) → CPS own/could (84.53M) → modeled holders (77.47M). Report clip mass at 0.98 and donor-sorting feedback (peers pooled on observed `offer`, `build_synthetic_firms.R:68`) | diagnostic gate | none | n/a |
| E5 | **I.B.2 P0**: first at old κ (decomposition), then κ re-solved to AFG | **conditional headline** (rule below) | κ only | drops ≈ invariant at first order; gains ↑ at <25 and 100–999 |
| E6 | §4980H statutory exposure appendix (Codex's monthly/30-FT/(a)-vs-(b) mechanics) plus logit-unit consistency: κ × exposure vs observed offer-rate levels | diagnostic | none | none in any score |
| E7 | 1000+ bracket via ε500+ = s·ε500–999 + (1−s)·ε1000+: κ1000+ at AFG 95% CI ends, and κ1000+ = 0 with implied ε500–999 = ε/s | sensitivity | κ per arm | reported, never selected |

**I.B.2 split, resolved.** Codex: bridge plus a separate arm. Me (R0): headline switch. Merged rule: *E5 becomes headline only if E4 passes a preregistered comparability test*, for example that I.B.2 × I.B.2.a reproduces CPS own/could within a stated tolerance by size for earnings ≥ $5k. If it fails, E5 stays a sensitivity and E4 is published alone.
- Why headline is still the default: AFG weights establishments by employees (Codex verified pp. 16–18), so I.B.2 is the estimand-consistent margin.
- What it actually changes: drops barely (E2 invariance); gains at <25 and 100–999 through a higher κ. Say that plainly so nobody reads E5 as a drop fix.
- Never force P0 to 84.53M or to 77.47M.

**AFG-vintage 2008–10 P0: drop from v0.3.5.** The tables are not on disk. The attenuation is pure logit curvature and moves toward CBO. Its data need (pre-ACA MEPS-IC by size and state) is the same as the v0.4 employer backcast (§3), so pair them there. No owner call is needed unless Mike wants it sooner.

**§4980H: diagnostic only (unanimous).** No ρ, no behavioral term, no gross-up in any score. The appendix states that constant law cancels, and that only mandate-changing policies would use the term.

## 2. v0.3.5 non-employer scope

| Item | Ruling | Spec |
|---|---|---|
| `21_v03_heldout.R:60` | IN | Subtract the S1/S2 own-ESI component from SM1S/SM2S before the 1% net-Silver shock (Codex). Print old and new seven bins. Preregister "weaker or unchanged." Test zero net Silver |
| W19: CMS OEP 2025→26 by age band; ACS >400% age share | IN | Both on disk. Freeze geography, age bins, weights, the D34 definition and the direct-purchase proxy before reading. ACS >400% was examined under v0.2 (`acs_age_test_v02`), so label it post-revision |
| `18_ledger.R` OASDI | IN, ledger-only rung | `ledger_tax_rate_split()` exists behind `ledger_esi_budget_split`. **Core v0.3 is internally inconsistent**: the wage side caps employer OASDI (`esi_passthrough_oasdi_cap = TRUE`) but the ledger offset does not. Audit below/across/above the cap, missing wages and dual holders; reconcile `mbi_ledger()`; disclose as output-changing (V7 precedent) |
| Arkansas | IN, audit only | `pct_target_lost` is 72.2% for AR and 28.7% nationally (`historical_tests.csv`). Match Sommers' denominator ("required to report") before any claim that SIPP would fix it |
| MediKids ECD | IN, audit only | Tabulate dual coefficient sign, counts, forced choices and EF/EPO/ECD flows by child count. `ecd_cal_mode = "target"` (1.51M) exists, but it changes base family calibration for every policy, so at most a labeled sensitivity, never headline |
| Hygiene | IN | `mbi_lambda` {0.1, 0.5}; orphan-test inventory; `run_projection.R` drift note; `fit_uninsured_wealth.R` restored or reclassified as an assumption; PO constants sourced or labeled. Fix the MBI +1.255e-12 M exception by summation order or compensated sum, **not** by loosening the 1e-12 rule |

Stop rules: carry `prereg_v03` §6.2 intact. v0.2.5 and v0.3 fixtures MATCH with switches off. AFG relative error < 1e-4 on every κ re-solve. Conservation < 1e-12 M and ledger < 1e-9 B on all six policies. Household Tier 2 backcasts may move ≤ 0.5 pp; a larger move signals an offer-side bug. No rung is chosen, ordered or promoted on CBO/Urban/RAND movement, and the PO overshoot widening is reported, not fixed.

## 3. v0.4 deferrals and the backcast gate

**Defer to v0.4:**
- $0-premium/billing friction and plan menus (CommCare collision: the conductor's point)
- Year-1 renewal inertia and the transition layer
- SIPP monthly hours (data missing)
- Firm C_drop, Calvo λ and Bellman option value
- §4980H behavioral term; AFG-vintage P0
- `budget_frac`, family √n scaling, `k(fpl)`, R0, generosity and network pricing
- Multi-insurer nesting
- Minimum-wage pass-through
- β above 400% FPL
- MediKids structural or ECD recalibration

**Gate (my R0 proposal, revised).** Make it "a preregistered held-out test of employer response to an *outside-option* shock" rather than a full 2014 ACA rebuild. A 2013 counterfactual on a 2026 CPS base mixes populations and bundles the mandate, the firewall and premium trends.

The cheaper design reuses existing machinery: `p3_switch_a()` ends adult expansion in a state set, and the predicted ESI offer and coverage change can be graded against the expansion-vs-non-expansion offer DiD (Semprini 2023; MEPS-IC state tables by expansion status, which must be downloaded).

Caveat: Medicaid expansion moves mostly <138% FPL workers, so the test has limited power for Marketplace-subsidy shocks. Pair it with the pre-ACA MEPS-IC pull. The gate binds any friction or vintage parameter, not v0.3.5 hygiene.

## 4. Grilling questions for Mike (recommended answer first)

1. **Release boundary.** Ship v0.3.5 as offer-side measurement fixes plus held-out and ledger hygiene, with no household refit and no behavioral friction, knowing PO insured will likely move further above Urban/RAND and ePTC insured past CBO? **Recommend: yes.** Publish the widened misses.
2. **P0 margin.** Make employee-weighted I.B.2 the headline P0 only if the eligibility bridge passes a preregistered tolerance, with I.A.2 and an old-κ decomposition shown beside it? **Recommend: yes.** It changes gains more than drops.
3. **Unmatched holders.** Freeze COW 0 ∩ PEMLR {5,6,7} as headline (sensitivity: matched-private mean d), and keep self-employed COW 6/7 on the v0.3 rule with a freeze arm, since no anchor exists either way? **Recommend: yes.** Changing the self-employed without an anchor is a one-directional choice.
4. **Mandate.** Accept a statutory exposure appendix and logit-unit consistency check only, with no ρ and no scored mandate term until a scored policy changes §4980H? **Recommend: yes.**
5. **v0.4 gate.** Require a preregistered held-out outside-option employer test (Medicaid-expansion offer DiD first), and approve downloading pre-ACA and state MEPS-IC tables, before any friction, vintage or mandate-response parameter enters a score? **Recommend: yes.** MediKids stays published with its dual-coverage flag in the meantime.
