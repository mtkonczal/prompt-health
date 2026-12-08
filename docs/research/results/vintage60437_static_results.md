# CBO 60437 at CBO's own vintage, static 2026: results

December 7, 2026. PROMPT v0.1.10 (`d72`). Reviewed by the adversarial reviewer (five must-fixes applied). Pre-registered at `c4d4b67`: `docs/research/decisions/vintage60437_decisions.md`, `docs/research/preregistrations/vintage60437_expectations.md`, script `choice_model/analysis/vintage60437_static.R` (committed before running). One thread-pinned R process, 31.9 minutes, exit 0. The G0 guard reproduced the committed reconciliation to 1e-6. Outputs: `results/vintage60437/`.

**Bottom line.** Stop rule: **fail on all three items, as predicted.** At CBO's June 2024 schedule and premium level, with `beta` and `kappa` refit so the model hits 60437's +3.4M insured and -3.5M employer coverage, PROMPT enrolls too many people below 400% of poverty and too few above it: 4.09M against 3.40M and 2.20M against 3.47M (ten-year reading); 3.78M and 3.85M at the nine-year reading. Each 400%+ entrant carries 1.56 times CBO's credit. The schedule vintage does explain the old below-400% excess, but only before the refit. Once the model is made to hit CBO's insured total at CBO's inputs, with an unaligned 2026 base, the excess comes back. The composition miss is not explained by schedule or premium vintage; microdata vintage is untested. The marketplace "hit" at 2026 inputs (+6.66M) does not hold at CBO's inputs (+6.28M against +6.9M, about 9% low). Gross credit cost lands near CBO's, through partly offsetting gaps. Under the registered rule, D34 closes as bounded, not resolved.

## Stop rule (verdict arm A1, `prem_scale` 0.89, index 1.212)

| Item | A1 | Pass band | CBO | Verdict |
|---|---:|---|---:|---|
| 1. Below-400% entrants (M) | 4.09 | 3.20 to 3.60 | 3.40 | Fail |
| 2. 400%+ share of entrants | 35.0% | 41% to 61% | 51% | Fail |
| 3. 400%+ credit per entrant | $4,204 | $2,019 to $3,365 | $2,692 | Fail (1.56x) |

Microdata bracket (registered as a follow-up only if item 1 or 2 came within 0.2M or 3 points): not triggered (0.49M and 6 points away).

## All arms

| | G0: `d72`, 2026 inputs | S0: schedule only | A0: `d72`, 2024 inputs | **A1: refit** | A1b: 0.85 | A1b: 0.92 | A2: refit to 3.78M |
|---|---:|---:|---:|---:|---:|---:|---:|
| beta (x 1e-3) | 0.830 | 0.830 | 0.830 | **1.336** | 1.336 | 1.336 | 1.707 |
| theta | 0.0255 | 0.0255 | 0.0255 | **0.0417** | 0.0417 | 0.0417 | 0.0422 |
| kappa (x 1e-4) | 1.69 | 1.69 | 1.69 | **2.30** | 2.30 | 2.30 | 2.21 |
| Base R0 | 1.035 | 1.034 | 1.009 | **1.035** | 1.025 | 1.042 | 1.035 |
| Insured (M) | 3.39 | 2.76 | 2.83 | **3.40** | 3.40 | 3.33 | 3.78 |
| Employer (M) | -3.50 | -3.22 | -2.67 | **-3.50** | -3.26 | -3.69 | -3.50 |
| Marketplace (M) | 6.66 | 5.77 | 5.23 | **6.28** | 6.08 | 6.44 | 6.56 |
| Medicaid (M) | 0.48 | 0.48 | 0.47 | **0.51** | 0.50 | 0.51 | 0.49 |
| Outside-marketplace nongroup (M) | -0.25 | -0.27 | -0.20 | **+0.11** | +0.09 | +0.06 | +0.23 |
| Offers lost (M) | 2.62 | 2.38 | 1.76 | **2.42** | 2.15 | 2.63 | 2.30 |
| Benchmark premium | -5.1% | -4.4% | -5.0% | **-6.6%** | -6.8% | -6.4% | -7.4% |
| Below-400% entrants (M) | 4.15 | 3.30 | 3.30 | **4.09** | 4.09 | 4.09 | 4.35 |
| 400%+ entrants (M) | 2.51 | 2.48 | 1.94 | **2.20** | 2.00 | 2.37 | 2.23 |
| 400%+ share | 37.7% | 42.8% | 37.0% | **35.0%** | 32.9% | 36.7% | 33.9% |
| Below-400% credit per entrant | $6,994 | $7,134 | $6,229 | **$6,161** | $5,852 | $6,420 | $6,142 |
| 400%+ credit per entrant | $5,215 | $5,317 | $4,520 | **$4,204** | $3,916 | $4,417 | $4,070 |
| Gross credit change ($B) | 48.6 | 41.7 | 34.0 | **36.9** | 34.3 | 39.3 | 37.2 |
| Net federal ($B) | 40.8 | 34.9 | 28.5 | **29.2** | 27.2 | 31.2 | 29.3 |

Entrants: positive modeled HIU marketplace gains by projected-income FPL (reconciliation proxy definition). Coverage: ESI-priority primary source. A1b holds A1's parameters (no refit). CBO 60437 for reference: insured +3.4, employer -3.5, marketplace +6.9, Medicaid +0.5, outside -0.5.

## By band at A1 (CBO nine-year reading, credits at index 1.212)

| Band | A1 entrants (M) | CBO (M) | A1 credit per entrant | CBO |
|---|---:|---:|---:|---:|
| Below 400% | 4.09 | 3.78 | $6,161 | $6,196 |
| 400-499% | 1.04 | 1.54 | $4,926 | $3,457 |
| 500-599% | 0.43 | 1.08 | $3,996 | $2,459 |
| 600-749% | 0.34 | 0.74 | $3,357 | $2,112 |
| 750%+ | 0.39 | 0.49 | $3,267 | $1,675 |

Below 400% at CBO's premium level, the credit per entrant matches CBO's to within 1%. Every band above 400% has too few entrants, each with 1.4 to 2 times CBO's credit. The shortfall is largest at 500-749%.

## Expectations scored

| Expectation | Result | Verdict |
|---|---|---|
| S0 insured 2.6-3.2, employer -3.4 to -2.8, below-400 3.3-3.9, 400%+ 2.2-2.6 | 2.76, -3.22, 3.30, 2.48 | Hit (below-400 at the edge) |
| A0 insured 2.5-3.2, employer -3.0 to -2.2, below-400 3.3-3.9, 400%+ 1.7-2.1 | 2.83, -2.67, 3.30, 1.94 | Hit (below-400 at the edge) |
| A1 beta 1.0-1.6e-3, kappa 2.0-3.5e-4 | 1.34e-3, 2.30e-4 | Hit |
| A1 below-400 3.6-4.2, 400%+ 2.1-2.8, share 34-42%, 400%+ credit $3,700-$4,800 | 4.09, 2.20, 35.0%, $4,204 | Hit |
| A2 beta 1.1-1.9e-3, below-400 3.8-4.4, 400%+ 2.2-3.0 | 1.71e-3, 4.35, 2.23 | Hit |
| A2 share about 39% | 33.9% | Miss (lower) |
| Stop rule: fail on all three | Fail on all three | Hit |

Not predicted: theta rises 63% (0.0255 to 0.0417) to hold R0 at 1.035. `spend_scale` lowers uninsured spending, and so the debt that theta prices, along with claims. Like the kappa shift, the theta shift is confounded by the claims scaling (decisions file). Outside-marketplace nongroup flips sign at A1 (+0.11M against CBO's -0.5M), so the D72 miss on this margin gets worse at CBO's inputs.

## Reading

1. **The schedule vintage explained the count, but the refit undoes it.** With `d72` parameters, CBO's cheaper current-law schedule brings below-400% entrants to 3.30M, right at CBO's 3.40M (S0, A0). It also cuts insured to 2.8M. Restoring +3.4M insured takes 61% more price response (beta), and the extra response lands mostly below 400% (+0.79M below, +0.27M above, A0 to A1). With beta, kappa and theta the only free parameters and the base still calibrated to observed 2026 enrollment, PROMPT does not match CBO's insured total without over-enrolling below 400% and under-enrolling above it. Part of this may be the unaligned base: shifters re-solved to 2026 enrollment under a cheaper schedule read as weaker tastes, which beta then has to make up (the reviewer's recorded dissent). Aligning the base to CBO's June 2024 baseline is untested.
2. **Above 400% the selection pattern survives the schedule and premium swaps and the refit.** Entrants above the old cliff are people with a large gap between the benchmark and 8.5% of income. CBO's entrants carry much smaller credits, which implies a wider group entering for small subsidies. Candidate explanations, all untested: employer droppers taking small credits; price responses at small subsidies larger than PROMPT's linear utility gives; and differences in entrant definition and income concept (CBO does not state Table 3's income concept, and the model counts entrants with a proxy). Microdata vintage is also untested.
3. **Gross cost lands near CBO's, through partly offsetting gaps.** Gross credit change $36.9B against $38.05B (nine-year) or $34.24B (ten-year); net federal $29.2B against roughly $31B. The knob band (0.85 to 0.92) spans $27.2B to $31.2B net. Gap decomposition (`cbo_comparison.csv`, A1):

   | Component ($B a year) | Nine-year | Ten-year |
   |---|---:|---:|
   | Below-400% entrant credits | +1.81 | +4.15 |
   | 400%+ entrant credits | -1.11 | -0.07 |
   | Incumbents (residual) | -1.83 | -1.40 |
   | Gross | -1.12 | +2.68 |

   Above 400%, the count shortfall is offset within the band by the 1.56x credit, so 400%+ dollars come out close to CBO's. Below 400%, the excess count is the main positive term. The result rests on fitted coverage and on the chosen premium scale. No cost verdict was registered for this static run: the conversions are fragile and the path run is the cost test.
4. **The fitted parameters are vintage-specific.** Refit at CBO's inputs: beta +61%, kappa +36%, theta +63%. The kappa and theta shifts are confounded by the claims scaling; beta is weakly identified. The range work (finish line item 4) should carry a vintage-fit arm.

## What this changes

No default, preset or fixture. Under the registered rule, D34 closes as bounded, not resolved (owner to record in `DECISIONS.md`): the 400%+ composition miss (too few entrants, each with too large a credit), the below-400% count excess at a fitted insured total, and the marketplace and outside-marketplace misses at CBO's inputs become stated limitations. No further D34 diagnostics. Next per `PROJECT_STATE.md`: the 2026-34 path at CBO's inputs against 60437 Table 2, by addendum, then 61734 at 2026 inputs.

## Addendum (December 7, 2026): baseline-alignment arm A3

Pre-registered at `11e4ca5` (`docs/research/preregistrations/vintage60437_addendum_2026-12-07_alignment.md`); script `choice_model/analysis/vintage60437_aligned.R`; outputs `results/vintage60437/aligned/`. It tests the reviewer's dissent: that A1's fail comes from leaving the base at observed 2026 enrollment. The base marketplace was raised by CBO's own vintage difference, +2.0M under 65 (June 2024 vs February 2026 baselines, 2027-34 means 15.70M against 13.67M, times 0.982). Guard passed (unaligned base R0 reproduces A0's 1.009409).

**Verdict (registered rule): no fit at CBO inputs with an aligned base.** The refit stopped at its first theta step: holding the base loss ratio at 1.035 called for theta 0.0611, outside the registered box (0.005 to 0.06). The step came from the prior slope (1.69 per unit of theta), so whether a solution exists just outside the box is not established. Under the addendum, the box is not widened after the fact. D34c stands.

**Where the extra 2.0M came from (`base_decomposition.csv`, `d72` parameters).** Uninsured -1.26M, employer -0.62M, outside-marketplace nongroup -0.19M (9% of the gain, under the registered 50% limit), Medicaid +0.08M. Singles +0.61M, families +1.39M. Adding people from the uninsured makes the base pool healthier: R0 fell from 1.009 to 0.990. Restoring R0 is what pushed theta out of its box.

**A3_0: aligned base, `d72` parameters, no refit.**

| | A0 (unaligned) | A3_0 (aligned) | Expected A3_0 |
|---|---:|---:|---|
| Base marketplace, under 65 (M) | 15.16 | 17.15 | L0 + 2.0, hit |
| Base R0 | 1.009 | 0.990 | not registered |
| Insured (M) | 2.83 | 2.71 | 3.0 (2.8-3.3), miss (lower) |
| Employer (M) | -2.67 | -2.95 | not registered |
| Below-400% entrants (M) | 3.30 | 3.36 | 3.5 (3.3-3.8), hit |
| 400%+ entrants (M) | 1.94 | 2.04 | 2.0 (1.8-2.3), hit |
| 400%+ share | 37.0% | 37.8% | 36%, close |
| 400%+ credit per entrant | $4,520 | $4,512 | $4,400, close |
| Gross credit change ($B) | 34.0 | 36.6 | not registered |
| Net federal ($B) | 28.5 | 30.6 | not registered |

**Reading.** At fixed parameters, aligning the base to CBO's larger 2024-vintage marketplace barely changes who enters: the 400%+ share moves from 37.0% to 37.8%, and credit per 400%+ entrant is unchanged. The insured gain falls rather than rises, against the registered mechanism. The alignment draws 1.26M people out of the uninsured into the base marketplace, which leaves fewer uninsured to respond. So a refit would need more beta than A1, not less, which would push below-400% entrants up again as in A1. That is inference from A0 to A1, not a run. The composition result does not depend on the base marketplace level. The marketplace-level part of the dissent is closed. Employer and uninsured levels and the schedule-absorption channel remain untested (addendum).

**Lesson for the path run.** Aligning marketplace levels moves the base loss ratio through who is added. The path run's June 2024 alignment must report R0 by year and must not refit theta to hold it.
