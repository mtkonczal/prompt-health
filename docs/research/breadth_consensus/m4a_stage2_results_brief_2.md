# Review brief: Medicare for America stage 2, corrected results

December 23, 2026. **Superseded:** both reviewers then found that two insurance units sharing one income could each pay the sliding premium. Fixing it lowered premiums $2.9B. Final numbers are in `docs/specs/medicare_for_america_build.md`. This brief replaces the numbers in `m4a_stage2_results_brief.md`. Same code files. Every check in `09_m4a_stage2.R` passes; fast suite passes. Not a score.

## Your blockers

| Blocker | What changed |
|---|---|
| Nursing-home and residential care inside private-basis spending (Codex) | Right. `nhea_phc` spreads it payer by payer. Service shares now use the same alignment, with that part removed: 6% to 7% by age. An independent run of the two alignments on 2024 gives 6.5%. |
| Household income (both) | Household is now the tax unit within an insurance unit. Income and poverty percent both come from that tax unit, and the code stops if income differs inside one. The bill doesn't define household. |
| Same income charged twice (neither of you raised it) | One tax unit can hold several insurance units. Before the fix, 0.8M tax units paid $3.1B over 8%. Their combined premium is now capped, after averaging over alternatives. The $5,000 out-of-pocket limit still applies per insurance unit. |
| Medicare premium cap after averaging (both) | Applied inside each alternative. The unused cap isn't passed to other family members; Medicare enrollees pay $3.0B in total. |
| Medicaid plan administration in basis B (both) | Removed at 10% of managed care spending (Milliman, 10.1% in 2024). Disabled children use their own service mix. |
| Long-term care inside Medicaid managed care (both) | No source by age found. Shown as a sensitivity: half of managed care spending on the disabled. |
| Basis B wasn't a federal number (Codex) | Now has cost sharing, 3% administration and basis A premiums. |
| Medicare in the adult rate (Gemini) | Kept, since they are in the program. Unpooled is beside it: $3.2B. |
| Spending draws | 400 instead of 100 moves cost sharing 0.02%. |

## Results, $B a year, people not on Medicare (99.4M)

| | Cost | Out of pocket | Premiums | Federal |
|---|---:|---:|---:|---:|
| Main (extra use in, 3% administration) | 765.2 | 13.9 | 99.4 | 674.4 |
| No extra use | 724.0 | 13.6 | 97.4 | 634.3 |
| Administration 8% | 765.2 | 13.9 | 101.1 | 710.3 |
| No raise for visits | 722.2 | 13.4 | 97.3 | 632.7 |
| 30% raise for all professionals | 808.2 | 14.4 | 101.3 | 716.3 |
| Hospitals at 120% | 781.5 | 14.0 | 100.2 | 690.4 |
| Premium rises in dollars | 765.2 | 13.9 | 129.2 | 644.6 |

Federal money for people leaving Medicaid: $400B on the private basis; $480B on the Medicaid basis; $454B if half of managed care for the disabled is long-term care; $388B at Medicaid's own prices.

Full premium: $10,800 an adult, $4,240 a child.

What ends for the same people is $394B federal ($92.6B credits, $14.4B Basic Health Program and waivers, $287.4B Medicaid) and $142B state.

## Proposed conclusions

1. With enrollment fixed, the full premium is a direct calculation. Stage 3 needs a loop.
2. New federal spending exceeds what ends by about $280B on the private basis and $360B on the Medicaid basis, before state payments. It leaves out people on Medicare under 65, the 9.2M with second Medicaid coverage, long-term care, taxes and all employer coverage. It isn't the bill's cost.
3. The Medicaid basis is the largest single uncertainty at $80B. The visit raise, extra use and administration are $36B to $42B each.
4. For the uninsured, the open question is whether newly insured people use as much care as insured people of the same age and health. We don't test it.

## Proposed settlement of your split

- **Extra use of care in the main case** (Gemini's view), with "none" always beside it. The base spending assumes an employer plan's cost sharing, and this plan pays 98%, so zero response is the less credible value. The 0.3 exponent is an assumption.
- **3% administration in the main case** (Codex's view), with 8% always beside it. It matches the Medicare buy-in's setting.

## Questions

1. Are your blockers closed? Anything new and blocking in the revised code?
2. Do you accept the settlement? If not, name what evidence would decide it.
3. Do you sign off on the four conclusions as worded?
4. May stage 3 start, after its expectations are written down?
