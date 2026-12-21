# Prereg Review: `docs/prereg_v035.md` (Claude Opus 5.5, `t66`)

Date: 2026-12-19. Read-only. I checked the arithmetic by hand, re-read the Abraham (2016) PDF (packet pp. 105–109), and read `18_ledger.R:276-345,565-580,725-745` and `26_medicare_buyin.R:680-720`. No R was run.

## Verdict: APPROVE WITH CHANGES (4 blocking, 5 non-blocking)

## What checks out

- **Exhibit 1.** d0 = 3.45/49.83 = 0.069235, a0 = 1.10/50.18 = 0.021921, r = 0.908844. Realized shares 1 − r^t = 9.12% / 24.93% / 37.99% / 61.55%; 10-year average 1 − r(1 − r^10)/(10(1 − r)) = 38.63%. All correct.
- **Exhibit 2 split.** Small: both 27.568, dropped 3.301, neither 48.334, added 0.993, so d0 = 0.10694, a0 = 0.02014, r = 0.87292. Large: d0 = 0.1487/18.961 = 0.00784, a0 = 0.1067/0.8531 = 0.1251, r = 0.8671. All correct. Using r = 1 − a0 − d0 as the eigenvalue of the two-state chain is right, and it does not require stationarity.
- **E4 recursion and stop-rule closed forms.** Permanent: 1 − r^t. Temporary: r^(t−3)(1 − r^3). Correct. `offer_temp_mult = 1` on the path arm avoids double attenuation.
- **E4 directions.** Back-of-envelope from the v0.3 offer-driven components gives 10-year ePTC ESI ≈ −0.81 + 0.386 × (−3.23) = −2.06M, PO ESI ≈ −1.53 + 0.386 × (−2.38) = −2.45M, PO insured ≈ +1.98 − 0.386 × 0.51 = +1.78M (Year 1: +1.93M). All consistent with the stated ranges.
- **E1 scope, E2 masking validation, I.B.2 kept as a sensitivity, 1000+ bracket, §4980H diagnostic-only, the 21_v03_heldout fix, W19 and the audits.** All match the R1 consensus.

## Blocking fixes

**B1. The headline r uses the wrong weighting.**
- Exhibit 1 is establishment-weighted, and 81% of establishments are small (Exhibit 2). Putting the pooled r on 1000+ firms (55% of matched holders) imports small-firm churn into large firms. The prereg forbids exactly that for Vistnes.
- PROMPT's P_i is a worker's probability that their employer offers, and AFG and the R1 bridge are employee-weighted. The paper reports worker-weighted gross flows on p. 107: 1.50% of workers were in dropping establishments and 0.73% in adding ones.
- **Fix:** headline r_w = 1 − 1.50/S13 − 0.73/(100 − S13), where S13 = MEPS-IC 2013 I.B.2 (share of private employees at offering establishments, in the archived 2008–19 tables). If S13 ≈ 85, r_w ≈ 0.93. That is an illustration until the archived table is read.
- Demote the establishment-pooled r = 0.9088 to a sensitivity. Disclose the cross-sample denominator (panel flows over a cross-section stock).
- Re-lock the E4 directions after the switch: r_w > r_all, so ESI losses fall a little further. This is pre-run and justified on estimand grounds, but record it as a post-draft change.

**B2. E3 swaps one inconsistency for two.** `ledger_tax_rate_split()` (`18_ledger.R:320-330`) has two problems:
- (a) It caps on *starting* wages with a binary `wages < cap`, so workers whose wage plus premium crosses $184,500 pay full OASDI on every moved dollar. The wage side, `cm_esi_pt_wage()`, prorates the room under the cap.
- (b) For 0 ≤ mtr_c < 0.0765, `fed_inc = pmax(mtr_c − ee_fica, 0)` floors the income-tax part, so the total becomes (ee_fica + er_fica)/(1 + er_fica) rather than the legacy (mtr_c + er_fica)/(1 + er_fica). That *raises* the offset for low-MTR (often low-wage) ESI losers. The file's own comment (line 319) limits the identity to mtr ≥ 0.0765.
- **Fix:** reuse the room-based crossing formula, and require `split$total == ledger_tax_rate(mtr)` identically for every below-cap worker at any mtr (unit test). The only allowed deviation is the employer OASDI above the cap.
- Re-state the E3 direction: as now coded, the net sign is ambiguous on low-wage-heavy reforms. Keep `mbi_ledger()` on the same corrected function.

**B3. Lock the comparator mapping now.**
- CBO's 10-year averages are compared only with the E4 10-year path average. Label that average a *fixed-2026-economy* path, because it is not `13_projection.R`, so it is not the same object as CBO's nominal 10-year average.
- Urban HIPSM and RAND COMPARE public-option results are static equilibria, so they are compared with the r = 0 long-run limit, with the path shown beside it.
- No Year-1 path value is compared with any outside model. Without this lock, the comparison could be chosen after seeing results.

**B4. One implementation, plus a cross-implementation test.**
- The holder and gainer drop/gain/freeze block is duplicated in `11_employer_offers.R:543-590` and `26_medicare_buyin.R:689-720`, and the V6 `mbi_ledger()` bug came from exactly this kind of duplication. E1, E2 and E4 would each need three-way edits.
- Factor one helper, for example `eo_offer_response(h, nh, dW, dWn, firms, prm, P_prev)`, that both files call.
- Add a test: `mbi_offer_dv()` with the buy-in inert must equal one `eo_scenario()` pass to < 1e-12, with E1, E2 and E4 each on.

## Non-blocking (add before lock)

- **N1. Disclose that 2014 is the treatment year.** Abraham's 2013→2014 flows include ACA-induced drops and mandate-anticipation adds (the paper says firms acted "in anticipation"). Under homogeneous Markov this biases a0 + d0 up, and r *down* toward frictionless.
  - Preregister the stationarity outcomes plainly: pooled a0/(a0 + d0) = 24.0% vs a 49.8% 2013 offer share, and <50 = 15.8% vs 38.5%. Both fail, so the chain was adjusting, not stationary. Only 50+ "passes" (94.1% vs 94.8%).
- **N2. r_50+ is illustrative only.** Exhibit 2's "offered in 2014 only" column has about 200 establishments, so large-firm adders are about 19. The Exhibit 2 sample is restricted on item response and is not Exhibit 1's sample. The 80.20 vs 81.03 gap (0.83 pp) is larger than the whole large-firm "neither" mass (0.75 pp).
- **N3. Add an r CI arm** from the published 95% CIs (dropped 3.16–3.74, added 0.94–1.25). Treating them as independent gives r ∈ [0.901, 0.917], or the worker-weighted analog under B1.
- **N4. State where E4 sits.** It operates inside the existing two-pass `eo_scenario()` and `mbi_offer_dv()` structure (WTP at φ, then P*, then P_eff, then solve, then recompute), with P_{t−1} fixed across both passes of year t. It is not a new fixed point.
- **N5. Wording.** Call r a "sourced persistence assumption" (rationale: `docs/research/v035/r2_opus.md` §3 and the R2 discussion), not an estimate. The firm-age rejection is already expected.
