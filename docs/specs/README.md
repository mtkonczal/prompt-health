# Policy specs

Specs drafted December 23, 2026; status updated December 24. All five policies have now been run as drafts on v0.3.15, and none can be cited. Results are in [what v0.3.15 covers](../v0315_policies.md). Mike approved the [Medicare for America build plan](medicare_for_america_build.md). Each spec says what the policy is, how the first version would be modeled, what it is compared with, and what the owner needs to decide.

- [Medicare for America](medicare_for_america.md), the larger public option. Chosen by the owner, December 23, 2026
- [Affordable CHOICE Act](public_option.md), the moderate public option
- [Medicare buy-in](medicare_buyin.md)
- [MediKids](medikids.md)
- [Individual mandate](individual_mandate.md), as a test of the model

The order for draft runs, and the list of open problems, are in the [breadth plan](../breadth_plan.md).

## Rules for all of them

1. **No scores until the spec is approved.** Later changes are dated and say whether results had been seen.
2. **One engine.** A policy can change who is eligible, what plans cost and cover, what credits pay, or what employers offer. It does not get its own premium solver, employer response or budget math.
3. **Simplest version first.** A feature is added only if it moves cost or coverage by a material amount.
4. **Outside scores are shown beside ours, never matched.** If an outside number is used as an input, it stops being a comparison.
5. **The old code stays until the new version passes its checks.** Its scores should not be cited.

## What reading the bills turned up

- MediKids covers everyone under 26. The earlier score stopped at 18.
- The Medicare buy-in bills start at 50. The earlier score started at 55. The bills also bar people who qualify for Medicaid, and the earlier score let them in.
- This Congress has at least three bills that add a public plan to the Marketplaces, and two of them also expand the premium credits. The credits have to be scored separately or they will swamp the public option.
- Medicare for America goes much further. It replaces Medicaid, CHIP and the individual market. A one-year draft for people under 65 was finished December 24.

The earlier public option, buy-in and MediKids scores also came from settings chosen before this review, so differences from the new versions are expected.
