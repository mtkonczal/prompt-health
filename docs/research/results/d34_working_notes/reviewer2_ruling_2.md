# Reviewer2 ruling 2: expiration-contrast pre-registration (PY2025 to PY2026)

2026-12-07. Reviewed the uncommitted `aca_expiration_contrast_decisions.md`, `aca_expiration_contrast_expectations.md` and `confounders_verified.md`. I opened no PY2025 or PY2026 CMS values.

**Verdict: approve with changes.** The design follows my ruling 1 conditions 1-6. Make the seven changes below before commit; none requires reading CMS values.

## Required changes

1. **Define E1 for the cross of model and observed bounds.** Under current law, every model enrollee at or above 400% has zero credit. In CMS data, most of their real counterparts would not apply for assistance and would appear in `FPL_OTHR`. So the model's all-people decline (62.3%) is the right analog only for the *lower* observed end, which nets out the `FPL_OTHR` increase. The reported-band decline (upper end) corresponds more closely to applicants. Compute R1 at both pairings, state which pairing governs the verdict, and use the full interval across both. Report the model positive-credit decline (100%) as descriptive only.
2. **State the price-vintage bias on E1.** The observed contrast includes the full 26% PY2025-to-PY2026 benchmark increase. CBO attributes about 4.3 points of the 2026 increase to expiration itself (`confounders_verified.md` item 8). The model contrast holds 2026 prices on both sides. Non-expiration premium growth bites hardest on unsubsidized enrollees at or above 400%. That inflates the observed E1 decline and biases R1 **down**. Say so where E1 is called cleaner: fail high is robust, a pass is weakened.
3. **Specify degenerate cases of R.** If the observed decline is at or below zero, or below a stated floor (for example 2%), set R as undefined and record the verdict as fail high. Do not report a ratio.
4. **Handle 65+ selections.** Bound 65+ selections as in the stock test: remove the change in `Age_GE65` wholly from the 400%+ bands at one end and from the lower bands at the other.
5. **Pre-register the `NR`/missing-cell rule.** If a used column is `NR` or missing in either year for a state, drop that state from both years, list it, and report the share of selections dropped. If more than 5% of selections are dropped, the endpoint is inconclusive.
6. **Explain the derivation of k.** The 0.58 first-year share is CBO's *uninsured* effect across all incomes. The rationale must say: (a) it is not specific to people at or above 400%; (b) inertia may be weaker for unsubsidized enrollees facing a full-price bill after auto re-enrollment, which argues for a tighter band at E1; and (c) k = 3 is a judgment call. Report the verdict at k = 2 as a labeled sensitivity, with no change to the primary rule.
7. **Recompute the CMS side from scratch.** The Programmer recomputes the CMS side from the PUFs in `references/` with md5 checks, in a script committed with outputs blank. It must not reuse `oep_2025_2026_change.csv`. Add to the interpretation rules: "E1 pass or fail low at matched prices means the stock-test P1 excess is attributed to price vintage or income concept, not response size."

Noted, no change: E2 is confounded downward, and the draft already calls an E2 pass weak evidence.
