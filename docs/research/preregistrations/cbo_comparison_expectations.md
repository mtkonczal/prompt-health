# CBO comparison (finish line item 3): expectations (D28)

December 8, 2026. PROMPT v0.1.10 (`d72`). Written before the run; companion to `docs/research/decisions/cbo_comparison_decisions.md`.

## 61734 net cost, FY2028-35 (item 1)

**Mechanism.** The model's gross credit CY2028-35 was $496B against $363-365B inferred (1.36). The ledger's net/gross on the path is about 0.82-0.84 (grid high arm), and CBO's deficit is about 0.81 of its inferred gross. So the net gap should be about the gross gap: the source is the credit level (D34: credit per 400%+ entrant about 1.6x CBO's; insured rising to +4.0M), not the offsets. The model's 2035 adds one more year at the path's growth rate.

**Expected:** model FY2028-35 net $390-420B, ratio 1.32-1.43. **FAIL, high.** A pass would mean the model's offsets are far larger relative to gross than CBO's, which the grid's 0.83 does not suggest.

## S.3385 in 2028 (items 2-4)

**Mechanism.** The temporary arm has fewer employer-offer drops (`offer_kappa_temp`/`offer_kappa` = 0.398 at both `s14` and `d72`). Fewer ESI leavers means more people insured overall (fewer drop to uninsured) but fewer marketplace entrants and less credit. The `s14` path already showed this in 2028: temporary against permanent, insured 4.09 against 3.40, marketplace 5.50 against 5.93, employer -1.76 against -3.01, benchmark -8.81% against -8.17%, gross 43.8 against 48.6. Applying the `s14` temporary-minus-permanent deltas to the `d72` permanent arm in 2028 (insured 3.51, marketplace 6.04, benchmark -8.3%):
- **Insured:** about 3.9-4.1M. **PASS.**
- **Marketplace:** about 5.5-5.7M, at the band's 5.58 edge. **Borderline; a coin flip.**
- **Benchmark:** about -8.5% to -9.3%. **PASS.**
- **Employer (fitted, reported):** about -1.8M, not -2.1M (a path effect, as at `s14`).

## S.3385 net cost, CY2027-28 (item 5)

**Mechanism.** The permanent arm's CY2027-28 lines at `d72` are gross $94.6B, exclusion gain $17.1B, Medicaid $2.1B. On the `s14` path the temporary arm's gross is 0.90 of the permanent arm's and its employer loss about 0.59. Scaling: gross 85.2, exclusion gain 10.1, Medicaid about 2.0, **net about $77B (range $74-80B)**. Ratio 1.12-1.21 against A ($66.13B), 1.22-1.32 against B ($60.54B). **Expected: FAIL (above $76.0B) or INDETERMINATE ($74-76B), high.** The source is the same credit level as item 1, partly hidden by A's window.

(The draft expectation, $83-88B with "somewhat more" credit in the temporary arm, had the gross direction wrong; corrected before the run.)

## What a surprise would mean

- Item 1 inside ±10%: the path's offsets are far larger than the static ledger implies. Check the exclusion index first.
- Item 5 PASS (within ±15% of both comparators): the temporary arm's gap is smaller than the permanent arm's. That would point to the permanent arm's later years (insured rising to +4.0M, premium growth) rather than the 2026 credit level.
- Marketplace 2028 inside the band while insured is high: more Medicaid or employer crowd-out than the static arm shows.
