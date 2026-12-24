# v0.3.15 Stage 2: faster solver

December 23, 2026. Branch `v0315-stage2-solver`. Config: `choice_model/config/v0315_fast.R`.

No behavioral parameter changed, and the new code is off by default. v0.3.10 stays the reference.

## What changed

- **Prices are solved together.** The old solver searched for the index rate, and solved the silver load again inside every step. The new one (`joint_solve()`, Broyden's method) updates both at once, plus the public option's silver load or the buy-in premium when there is one. If it fails, the old solver takes over.
- **Offer values stop at one cent** (`offer_cv_tol = 0.01`), not 1e-8 dollars.
- **The employer-offer loop stops at 1e-5**, not 1e-8, in the largest change to any offer probability.
- **Premium tolerance is looser:** 1e-7, against 1e-10 and 1e-11 in the lock.

The 30% budget rule makes premiums jump slightly as people cross the cutoff, so an exact solution sometimes does not exist. The solver then takes the best point if its error is under 1e-5, and flags the result `prem_discontinuous`.

## Match to the locked scores

The pass mark was set before the runs: 0.001M people, $0.01B and 0.001 points on the benchmark premium. The buy-in was to be judged against its own $0.50 premium tolerance. All six policies pass the tighter mark.

| Policy | Locked (s) | Fast (s) | Speedup | Largest people gap | Largest dollar gap |
|---|---:|---:|---:|---:|---:|
| Permanent credits | 818 | 92 | 8.9x | 1 | under $0.00001B |
| Temporary credits | 748 | 98 | 7.6x | 2 | $0.00001B |
| Work requirements and redeterminations | 700 | 123 | 5.7x | 1 | $0.00001B |
| Public option | 2,155 | 236 | 9.1x | 3 | $0.00001B |
| MediKids | 1,316 | 215 | 6.1x | 1 | under $0.00001B |
| Medicare buy-in | 3,966 | 194 | 20.4x | 28 | $0.0001B |

Times are single runs with another model process going, so they vary. An earlier run of the same policies was up to three times slower. Each process also spends about a minute on calibration.

Ten-year paths, largest gap in any year:

| Path | People | Net federal cost | Ten-year net cost |
|---|---:|---:|---:|
| Permanent credits | 56 | $0.00003B | $0.0001B |
| Temporary credits | 10 | $0.00001B | under $0.00001B |
| Public option | 6 | $0.00001B | $0.00003B |
| Medicare buy-in | 85 | $0.0004B | $0.0008B |

Full tables: `results/v0315_stage2/`. The first three paths ran just before the last patch, which for them only added flags and messages. The buy-in path and all six static scores ran on the final code.

## Tests

The fast suite passes, including the new `test_joint_solver.R`. All 12 slow tests pass. They mostly use the old solver, so they show that the defaults still work. The comparisons above are the evidence for the new one.

A second agent reviewed the diff without running it. It confirmed the equations and unchanged defaults, and found two defects, both fixed:

- Points accepted beside a jump were reported as clean. They are now flagged.
- The joint buy-in solver could settle on a second solution and hide an unraveling pool. If the premium ends more than 1.5 times above or below its starting value, the old search now decides.

## Limits

- **The ten-year buy-in path still takes 46 minutes.** Its prices often land beside a jump larger than 1e-5, so the old solver takes over. Replacing the 30% rule in stage 3 should remove the cause.
- The comparisons cover the policies above at 2026 parameters. Any new design should be checked once against `prem_solver = "nested"`.
