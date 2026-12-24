# Medicare for America, stages 4 and 5: firms and employer decisions (design)

December 24, 2026. Follows the approved [build plan](../../specs/medicare_for_america_build.md). Written before any result.

## Stage 4: rebuild the firms

1. **Who is in.** Every CPS wage worker with a job last year (`LJCW` 1 to 4, earnings above zero), any age, covered or not. Pay is the longest job's (`ERN_VAL`). Government employers are built separately.
2. **Size.** `NOEMP`, re-ranked to the average of Census SUSB 2022 and MEPS-IC 2025 employment shares, as the locked builder does. Five MEPS-IC classes. Within a class, headcount is drawn from SUSB's finer bins.
3. **Does the firm offer?** Yes if this worker is covered or could be, or says the employer offers to someone (`ESIOFFER`). Then only workers without an offer of their own are switched, at random, to hit MEPS-IC's share of workers at offering firms, separately for under 100, 100 to 999 and 1,000 or more.
4. **Coworkers.** Each worker anchors one firm and draws coworkers, up to 150, within size, offer status and sector. Pay clusters by one number, `rho`, the share of variation in pay ranks that lies between firms: the firm's level is drawn given the anchor's rank, coworkers given the firm's level. That keeps the overall pay distribution intact.
5. **`rho` is set to one published fact:** the share of private workers in establishments where at least half earn low wages (MEPS-IC I.B.1), by size.

**Checked, not fitted:** eligibility and enrollment by size; payroll shares by size (SUSB); offers, eligibility and enrollment at low-wage and other employers. **Stop rule:** offers, eligibility and payroll share within 5 points for under 100, 100 to 999, and 1,000 or more. Coverage may miss by more, since the CPS counts people and MEPS-IC counts jobs. We report it.

## Stage 5: employer decisions

- **Cost of offering** for each worker, from the stage 3 solution: employer share if on the plan, the 70% contribution if they opt out. Summed over the firm.
- **Cost of not offering:** 8% of the firm's payroll if large, zero if small.
- **Cases:** nobody drops; drops if it saves 25%, 10%, or anything. Small firms save 100%, so they drop in every case but the first. We show small and large separately.
- **Government employers keep offering** (their plans qualify automatically), with the other reading beside. Self-employed owners with their own plan are treated as small firms. People with employer coverage but no job last year keep it.
- **If a firm drops,** its workers lose the offer and the contribution, and choose again. People held constant move if the policyholder's firm drops.
- **Large firms that don't offer** start paying 8%.
- **Taxes:** the change in untaxed employer spending and pretax worker premiums becomes wages, taxed at each worker's federal income and payroll rate.
- **Bottom line:** public plan cost, less premiums, contributions and 8% payments, less programs that end, less added tax. Both preference ends. Partial enrollment beside full.

**Expectations.** No drops repeats stage 3 closely. Any savings: all small firms and 40% to 70% of large-firm workers' employers drop. 8% payments of $200B to $400B. Federal cost is lower with drops than without, unless lost contributions outweigh the 8%.

## Questions

1. Is anything here wrong enough to stop the build?
2. Partial enrollment: is "people uninsured today stay uninsured unless they had an employer offer that ends" a fair lower case?
3. Is there a better published fact to set `rho`?
