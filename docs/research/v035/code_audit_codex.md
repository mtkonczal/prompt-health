# Phase 2 code audit | Codex Astra | v0.3.5

**APPROVE WITH CHANGES.** Resolve the offer-state and legacy issues before scoring. Hold E3 out
of headline results until its tax-year mismatch is resolved, as allowed by preregistration §3.
I reviewed the requested diffs and test file, ran the thread-pinned test_v035_plumbing.R (passed),
and ran read-only R diagnostics on the staged v6 files. I did not run full policies or fixtures.

## 1. Blocking fiscal issue

* R/18:344–383 assumes the employee OASDI component embedded in the MTR switches off at $184,500.
  base_file/policyengine/run_pe.py:34,292–311 uses **2025** taxes and a $100 forward difference.
  The cached rate loses employee OASDI at $176,100, including partial exposure just below that point.
  In asec2026_persons_v6_areas.rds, all 360 unweighted under-65 rows with pe_wages in
  [176100,184500) have pe_fed_payroll_mtr_wages minus pe_fed_mtr_wages < .04 (median .01548828).
  These are base rows, not an estimate of affected policyholders. The synthetic .3165 example hides this.
* At $180,000 the code removes .062 from a combined MTR already missing that component.
  Off-budget OASDI is separately added on the first $4,500. On-budget tax is understated throughout
  the restored wage interval relative to using the correct embedded rate. Above $184,500 the code
  correctly uses mtr + .0145. Below both caps without crossing, the helper reproduces legacy totals
  algebraically, including .05. Missing wages assume full room.
* Separate embedded 2025 OASDI from 2026 restoration room. Use the $100 overlap fraction at the old
  threshold with explicit missing-MTR fallback, handle clipping consistently, and test $176,050,
  $180,000 and $184,500. Reconcile the resulting departure from raw legacy below-cap identity in
  the mismatch band **before** scoring or use the preregistered legacy fallback. Leave the cache alone.
* The test compares employer wages to cm_esi_pt_wage at wages **plus ee**. R/18_esi_contrib:201,229
  actually passes WSAL_VAL alone. Employee-first allocation prevents spending room twice but changes
  the crossing point. Disclose this fiscal assumption and isolate it from the unchanged behavior path.
* Ordinary S12/SPO12 now use separate holders before weighting. This also changes second-holder MTRs
  well below the cap. Decompose that from proration and the legacy MBI low-rate floor. Net sign is open.
  MBI passes split TRUE, PO exclusion and all three path calls forward the split, and proration propagates.
  For optional PO employer access R/28:105–114 halves the joint public share when only one qualifies.
  R/18 applies that half to both holders despite distinct tax rates. Preserve holder identity or guard
  this combination. It does not affect the no-employer-access PO headline.

## 2. Blocking offer and regression contracts

* R/11:755–796 and R/26:924–959 correctly check max absolute d/g change and stop at the configured cap.
  On convergence both break BEFORE solving with the new response. R/11 returns old two-way dv and
  history with new holders and P_state. MBI returns new dv with old evaluation and history. The residual
  is bounded for d/g, but clipped probabilities can hide larger latent changes carried into the next year.
  Return the last price-solved response consistently, using the next evaluation only for the residual,
  or solve and recheck the committed state. Test that history, dv, ledger inputs and saved stocks agree.
* R/26:489–492 changes fPM arithmetic unconditionally. The compensated sums at :996–1048 are genuine,
  with no residual plug, but both changes prevent guaranteeing bit-identical E0. Gate the numerical
  changes for legacy replication, then certify stable totals separately on the same records. R/18 path
  and R/28 PO now also change legacy split=TRUE callers with prorate=FALSE. Preserve or log that departure.
* E4 exact zero needs a guard. On synthetic_firms_M_v6.rds private P0, the r=0 no-shock logit round trip
  changed 2,421 values by up to 1.11e−16. Set P*=P0 for zero index shifts in E4 only, retaining decay
  from nonzero prior gaps. Reject missing h/nh state components when support exists and assert finite
  interior P_eff every year. The current key check only validates supplied vectors.

## 3. Verified and still to demonstrate

* One eo_offer_response serves both solvers. Raw NOEMP precedes overwrite, unknown sizes stay outside
  donors, holder/gainer means are separate, E1 masks are unmatched-only, and keyed overrides hold P0.
  Both paths pass prior stocks unchanged through iterations. Temporary expiry keeps the offer loop active.
* Test §6 compares inert MBI against reconstructed helper calls with zero family offers. Add a real
  eo_scenario pass with f1/f2, positive gains, shuffled keys and nonzero price feedback. Require actual
  MBI conservation, E2/E3 coverage and premium identity, converged r=0 parity and off-switch fixtures.
* Silver fix passes. SMkS minus Sk isolates net Silver, zero-net rows stay zero and legacy results remain visible.
