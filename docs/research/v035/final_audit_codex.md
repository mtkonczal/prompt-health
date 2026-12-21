# Core v0.3.5 independent final audit | 2026-12-21

**APPROVE WITH EDITS.** The scores reconcile. Before release, record the two
additional stop-rule exceptions below as dated deviations and obtain sign-off.
The December 20 speed addendum covers neither exception.

## Required disclosures

1. Preregistration rule 5 requires coverage error below 1e-12 M on every path.
   Both primary ePTC paths reach +1.521894e-12 M in year 3, roughly 0.0000015
   person. D7 misses permanent Vistnes strict A (1.07514e-12 M). List strict B
   separately for permanent and temporary (1.17772 and 1.23412e-12 M).
   The ePTC ladder driver at lines 328–331 warns at 1e-12 and stops at 1e-11.
   Several secondary drivers also enforce 1e-11. Preserve the original threshold
   and label these as numerical exceptions. All six static rows pass, including
   MBI at −4.84057e-14 M.
2. Rule 2 fails for Vistnes strict B in year 2 on both ePTC paths. The gap
   is 0.0180167. The driver carries state A forward (v035_phase3_eptc_last3.R,
   lines 137–165). Label both paths diagnostic and exclude from converged ranges.
   The two states differ by 28.8 insured, 132.1 ESI and $2.485M federal cost.
   These are year-2 differences only. D10 identifies pid 3198702 as the trigger.
   The CSV counts one holder and ten gainers moving above 1e-4. It contains
   no pid or budget-screen trace, so I could not independently verify causation.
3. Correct D10 and preregistration line 64. All six final static scores and
   40 primary years meet 1e-8. E0 through E3 use legacy two-pass comparisons
   (permanent E0 gap 0.468). PO and MBI E0 R3c are imported. C3 reports
   3.55e-14 agreement with the ePTC CSV, insufficient to certify bit identity.
   Label temporary static r=0 as the legacy discounted comparator.

## Independent checks

- Both full SHA-256 hashes match the decisions file. Dynamic overrides change
  only persistence and temporary multipliers. Tier 2 matches v0.3 byte for byte
  across 44 rows. I audited outputs and drivers without rerunning model tests.
- Four E4 static rows match the ladder. All persistence summary fields reproduce
  from 40 annual rows. Federal components reconcile within 1e-9 B across the
  static, ladder, primary and 11 employer sensitivity rows. Reported ledger
  residuals there are zero. Secondary summaries omit annual ledger residuals.
- All 20 reverse-shock contrasts equal expansion minus nonexpansion. All-size
  effects are −0.07210 pp at r=0 and −0.01338 pp in year 3. I.B.2 refitting
  reduces max AFG error from 29.29% to 1.39e-7. Both CI fits clear 1e-4.
- Paired ePTC maxima at 1e-4 reproduce at 0.03556% permanent and 1.01145%
  temporary. Temporary at 1e-5 passes all 23 metrics (max 0.01087%). PO passes
  seven ratios of maxima (max 0.00696%). This statistic does not bound each
  annual relative error. Only Abraham pooled and BDS remain for PO, as disclosed.
- Recomputed annual lost-offer gaps using permanent r=0 for both ePTC paths.
  Mean gaps in pp are +0.28782 permanent, +0.11607 temporary, +1.06996 MBI
  and +1.23915 PO. Fixed-price permanent averages 29.98372%. Update prereg
  line 117 to 29.98% realized and 70.02% attenuated, and line 29 to 18.53%
  in year 3. D12 tests offer shares only. Repriced fiscal accuracy remains open.
