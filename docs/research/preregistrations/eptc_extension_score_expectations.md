# Enhanced credit extension score: expectations (D28)

Registered December 12, 2026, before any v0.2 extension run. Companion: `eptc_extension_score_decisions.md`. Ranges are the drafter's judgment from the evidence named; the owner and reviewer should challenge them before commit.

## What is already known (seen, so not blind)

- v0.1.10 (`d72`, fit to CBO 60437): permanent arm +3.40M insured (fitted), −3.51M ESI (fitted), Medicaid +0.22M; FY2026–35 net $474.7B (1.36 times CBO); S. 3385 2028 +4.06M insured (`cbo_comparison_results.md`).
- Backcast 1 (expiration, 2025 base): L individual market −26.5% against −18% observed; v0.1.10 −26.7%. A is −18% by construction.
- D86 Addendum: under expiration, eligible members' family Medicaid/CHIP fell 0.175M on the fixed code: gated families −0.047M (to ESI), ungated families observed uninsured −0.077M (to uninsured), ungated families with children on the employer plan −0.045M.

## Mechanism

The enhanced schedule lowers the applicable percentage at every income and replaces the 400% FPL cliff with an 8.5% cap. Five channels:
1. **Re-entry below 400% FPL.** Already-eligible people enroll at lower net premiums. β sets the size: L reproduces its literature studies, which are about four times as price sensitive as 2026 enrollees (A1). A scales this down.
2. **Entry above 400% FPL.** New eligibility, concentrated among older enrollees under age rating.
3. **Employer to Marketplace.** Offer drops through the synthetic firms (`offer_kappa_size`, held at L's values in A) and worker switching. Not refit to CBO in v0.2, unlike v0.1.10.
4. **Medicaid/CHIP.** CBO attributes its +0.5M mainly to offer drops. The D86 decomposition, mirrored, splits the model's eligible-member family Medicaid/CHIP gain (D88 counts eligible members; children carry 99%) into two parts:
   - **Reverse welcome mat, about +0.12M** (0.077M in ungated families observed uninsured + 0.045M in ungated families with children on the employer plan): a cheaper Marketplace raises the probability of family alternatives that put eligible members on Medicaid/CHIP. No literature estimate anchors its size.
   - **Employer substitution in gated families, about +0.05M** (mirror of −0.047M): eligible members move from the family ESI plan to Medicaid/CHIP as other members leave ESI. This is CBO's channel.
   The total is about +0.17M under L. The mirror need not be symmetric: the extension starts from the 2026 base, the expiration from 2025.
5. **Pool.** Healthier entrants lower the gross benchmark.

## Expected results, arm P, steady state

| Item | L | A (headline) | Envelope | Expected grade |
|---|---|---|---|---|
| Insured | +3.4M to +4.8M | +2.3M to +3.6M | +3.2M to +5.0M | L pass; **A likely miss low** |
| Marketplace | +5.5M to +8.0M | +4.0M to +6.0M | CBO +6.9M; Urban +7.3M subsidized | reported |
| ESI | −1.5M to −3.5M | −1.2M to −3.0M | CBO −3.5M; Urban −3.2M | reported |
| Medicaid/CHIP | +0.15M to +0.40M | +0.10M to +0.30M | CBO +0.5M; Urban +0.4M | reported |
| Reverse welcome mat (ungated) | +0.08M to +0.16M | +0.05M to +0.12M | none | reported |
| Employer substitution (gated) | +0.03M to +0.08M | +0.02M to +0.07M | CBO's channel | reported |
| Share of entrants at 400%+ FPL | 25% to 40% | 22% to 38% | at least 40% | **likely miss low, both** |
| Credit per 400%+ entrant (2026 $) | $3,400 to $4,500 | $3,300 to $4,500 | $2,019 to $3,365 | **likely miss high, both** |
| Deficit FY2026–35 | $400B to $500B | $300B to $420B | $297.3B to $402.3B | **L likely miss high**; A uncertain |
| Benchmark | −4% to −8% | −3% to −6% | CBO −7.6% | reported |

**Why A should land low.** A imports a year-one response into a steady-state model. CBO's own path is damped early (+2.0M in 2026, +3.5M in 2027, then a plateau near +3.66M), so a model fit to year-one behavior should sit nearer CBO's 2026 to 2027 values than its plateau. A miss low for A is then a statement about the calibration's horizon, not about the choice structure.

**Why L should miss high on cost.** The v0.1.10 cost gap was a credit-level gap (net and gross both about 1.37 times CBO) traced to credits per 400%+ entrant and 2026 premiums (D34). Neither source changed in v0.2. Under A fewer people enter; 89% of CBO's credit increase comes from new enrollees (60437 p. 6: $369B of $415B), so cost falls about in proportion. Credit per 400%+ entrant was about 1.6 times CBO's in v0.1.10 (D34) and depends on who enters, not how many, so A does not fix it.

**Why the 400%+ share should miss low.** The v0.1.10 entrant mix was too low-income (D34), Backcast 1 shows the model spreading the response evenly instead of concentrating it at the cliff, and A cuts the response everywhere (calibration A expectations).

## D88 sensitivity (ungated eligible members held at base)

The sensitivity removes only the reverse welcome mat; employer substitution in gated families stays. Medicaid/CHIP gain falls by about 0.12M (L); insured falls by 0.06M to 0.12M, because some of those members would otherwise have been uninsured. Marketplace and ESI change by under 0.03M. If the gap is above 0.25M, the welcome-mat channel is larger than the expiration implied: report it as a finding.

## Arm T, 2028

Frozen offers (graded run): no ESI loss from offer drops, so fewer people move from ESI to the Marketplace and fewer fall to uninsured; insured at or above P's, Marketplace below. ESI change −0.3M to −1.0M (worker switching only). The permanent-offer run gives ESI −1.5M to −3.5M; CBO's −2.1M should sit between the two. L: insured +3.6M to +4.8M (pass likely); A: +2.6M to +3.9M (miss low likely). Benchmark −6% to −10%.

If A does not exist, no extension run happens until the owner rules (decisions file).

## What would surprise us

- A inside the insured envelope with L above +5.0M: the β-independent part of the response (D89 Addendum 3) is larger for the extension than for the expiration.
- Medicaid/CHIP above +0.5M under L: the mirror is larger than 0.17M or offer drops move more children than in v0.1.10.
- A cost inside ±15% while insured is low: credits per entrant are higher than expected.
- Any nonconvergence in arm P under A.
