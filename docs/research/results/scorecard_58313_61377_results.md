# Scorecard rows 58313 (family glitch) and 61377 (Medicaid losers): results

December 8, 2026. PROMPT v0.1.10 (`d72`), registered at `b991826` (`docs/research/decisions/scorecard_58313_61377_decisions.md`, `docs/research/preregistrations/scorecard_58313_61377_expectations.md`, cleared by adversarial review after four changes). Nothing refit. Script `choice_model/analysis/scorecard_58313_61377.R`; outputs in `results/scorecard/`. Units: millions of people; dollars in billions a year, 2026 dollars.

## Row 1: CBO 58313, family glitch fix

Permanent offer response (scored). CBO targets are its 2023-32 averages divided by 0.91 (the ramp).

| Item | `d72` | CBO steady state | Ratio | Band | Verdict | `s14` (same script) |
|---|---:|---:|---:|---|---|---:|
| Nongroup | +0.74 | +0.99 | 0.75 | 0.64 to 1.34 | **PASS** | +1.12 |
| Employer | -0.44 | -0.66 | 0.67 | -0.89 to -0.43 | **PASS** (at the edge) | -0.77 |
| Uninsured | -0.55 | -0.44 | 1.24 | -0.59 to -0.29 | **PASS** | -0.84 |
| Medicaid/CHIP | +0.25 | +0.11 | 2.24 | 0.01 to 0.21 | **FAIL** | +0.48 |
| Credit outlay (reported) | +7.02 | 4.60 (FY2026) | 1.53 | not scored | n/a | +10.32 |

Also reported: 3.08M people newly eligible (both presets); benchmark +0.34%; offers lost small. Credit per net new nongroup enrollee is $9,500, against CBO's about $4,600 (2.0x), the same as at `s14` ($9,200). The reverse direction (fix-calibrated base, glitch re-imposed, household-only, sign flipped) gives nongroup +0.55, employer -0.26, uninsured -0.47, Medicaid +0.18 and $6.1B: smaller on every margin, as expected, and on the same side of CBO on each.

**Against expectations: a miss, reported as a surprise.** I expected `d72` to shrink the coverage moves by 5-15%; they shrank by 34-49% (nongroup -34%, uninsured -35%, employer -43%, Medicaid -49%). So uninsured passes where I predicted a fail. Medicaid still fails (2.2x, down from 4.4x), and the credit outlay fell to 1.53x CBO's FY2026 figure. The same script at `s14` reproduces session 15 to the third decimal (exploratory check, `results/scorecard/glitch_s14_log.txt`), so the change comes from `d72` and not from code drift since November. `d72` changed two things: per-member family tier constants and a joint refit (`beta` -21%, `offer_kappa` -31%, `un_debt_theta` 0.030 to 0.0255). This is a family-only policy, and the shrinkage is larger than `beta` alone suggests, so the per-member constants are the likely main channel. That is not separated; the stop rule closed at "d72, not drift."

**Reading.** Under `d72` three margins sit inside the bands, but the shape is not CBO's. The nongroup gain is about 25% low and the employer loss 33% low, while the uninsured fall is 24% high. So the model draws new enrollees from uninsurance much more than CBO does: the uninsured fall is 0.74 of the nongroup gain, against CBO's 0.44. The over-response mechanism registered after review (too many predicted uninsured in the glitch-exposed segment) fits this pattern. Medicaid/CHIP is still too large (the mechanism stated in the expectations, public-eligible children following the family off the employer plan, survives). Credit per new enrollee is 2.0x CBO's. The reviewer's premium-vintage estimate (CBO priced 2026 with a 2022 projection; actual 2026 benchmarks are roughly 20% higher, worth about 1.25-1.3x in credits) leaves about 1.6x unexplained. That is close to the D34 finding that credit per 400%+ entrant is 1.6x CBO's. The match in size is suggestive only: the populations differ and neither gap is decomposed.

## Row 2: 61377 / 61837 sec. 71115 and 71119, where Medicaid losers go

Re-run, not blind (the `s14` grades were seen). Provenance pins and count gates passed; conservation residuals below 5e-13.

| Switch | Statistic | `d72` | `s14` (D45) | Band | Verdict |
|---|---|---:|---:|---|---|
| A, expansion repeal | s_UN | 0.634 | 0.634 | PASS 0.38-0.56 | **FAIL** |
| B, work requirements | s_UN | 0.878 | 0.880 | at least 0.80 | **PASS** (all three tests; dMKT_unsub / L 0.018) |

Switch A detail at `d72`: L 14.96M; s_UN 0.93 at 0-50% FPL, 0.80 at 50-100%, 0.16 at 100-138%, 0.30 at 138-200%, 0.81 at 200%+; pooled 50-200% 0.47 (inside CBO's range); excluding 50-100%, 0.57 (PARTIAL range). Benchmark +3.9%, credit outlay +$39.5B a year. As expected, the shares barely move with `d72`: below 100% FPL there is no credit, so `beta` has little to work on, and that mass (9.2M of 15.0M) sets the aggregate. The expectation (0.63-0.67, FAIL) held. The cause is the one stated at D45: Switch A removes every expansion adult, concentrated below 100% FPL, while CBO's options remove a partial, higher-income mix. That is a definitional gap as much as a model miss.

## Scorecard rows

| CBO estimate | Inputs | Fitted | Held-out result |
|---|---|---|---|
| 58313 family glitch fix | 2026 (`d72`), glitch base recalibrated to observed 2026 coverage | nothing for this rule | nongroup, employer, uninsured **pass** (0.75, 0.67, 1.24 of CBO); Medicaid **fail** (2.2x); credit per enrollee 2.0x (reported) |
| 61377 expansion repeal (Switch A) | 2026 (`d72`) | nothing | uninsured share of losers **fail** (0.63 vs 0.38-0.56); pooled 50-200% FPL 0.47 inside |
| 61837 sec. 71119 work requirements (Switch B) | 2026 (`d72`) | nothing | **pass** (0.88 vs at least 0.80) |

## Not established

Which part of `d72` shrank the glitch response (per-member constants or the refit); the size of the 2022-to-2026 premium vintage gap; the revenue offset; 61377's dollar offset (no Medicaid ledger); 58313's ePTC estimate (needs 2022 inputs, not on file).
