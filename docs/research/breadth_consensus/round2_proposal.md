# Round 2: executor's proposal

December 23, 2026. Both reviews are in. Read-only rules still apply. Reply in under 350 words: for each numbered item, **agree** or **object** with a reason and a specific change. Then list anything that would stop you from signing off.

## Already agreed by all three

- Branch `breadth-drafts`, locked v0.3.15, no refit. The next run is generic to CHOICE, one change at a time, led by the gradual employer response, at `rho` 0 and 0.25.
- Keep the existing within-tier choice (`po_compose`) and drop the spec's fixed-share idea. Mike has to approve that change to the spec.
- The budget limit in the lock is 100% of income. Three files wrongly blame a 30% cutoff.
- The 5.1M lost offers under CHOICE plus enhanced credits is the total against current law, in workers. The part added by CHOICE is 3.0M.
- MediKids runs hold offers fixed; the handoff says otherwise.

## Where the two reviews differ, and the proposal

1. **Full recursive check of the gradual response (Codex).** Already done for the generic option on earlier versions. In `results/validation_v2/v0310/option_b_po_v0310.csv` the `c_*` columns are the recursive path and `diff_*` the gap: at most 0.002M insured, 0.008M employer, $0.02B, across all ten years. Proposal: don't repeat it for generic. Do one recursive path for CHOICE only if its year-10 premiums move much more than generic's did.
2. **Equal-price check.** Misses by 0.014M (0.064M against a 0.05M limit) at `rho = 0`. Gemini is right that the older 0.17M reading was at `rho = 0.25`, where private prices still fall, so it never showed that `rho = 0.25` was a mistake. Proposal: find the cause in one session, then fix it or document it. It doesn't hold up the comparison, because the effect is about 2% of CHOICE's insured gain. Do not move the limit.
3. **Medicare for America.** Codex: plan it right after the comparison. Gemini: wait for the core audit. Proposal: write the build plan (paper only) right after the comparison, because breadth is Mike's goal and its new parts don't depend on the audit. No code until Mike approves the spec, and no score until the shared checks in item 4 are done.
4. **Core audit, bounded.** Three items, each measured once: (a) offers that follow the wrong person's employer: count them and measure the effect; (b) why the mandate barely moves premiums: compare claims of people it adds with those already enrolled; (c) credits against CBO on the same years and premium levels. Any fix waits for one new locked version, which Mike approves. No open-ended diagnosis.
5. **Credits tied to the public plan lower coverage, where RAND finds a gain.** One bounded look during the comparison. If it isn't explained, report it as unresolved.
6. **Buy-in and MediKids.** Buy-in: add the gradual response and low-income cost sharing once Mike decides on supplemental coverage. MediKids: keep the current range, labeled as depending on assumed sign-up, no new behavior.
7. **Finish line for this round.** One table, all policies, same year, same dollars, with employers fixed, gradual (years 1, 5, 10) and full where the policy has an employer response, each beside outside estimates with policy differences noted. Everything not needed for that table is deferred, including ten-year runs of new policies.
