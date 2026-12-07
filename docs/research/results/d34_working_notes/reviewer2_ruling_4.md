# Reviewer2 ruling 4: state-level paid-enrollment contrast pre-registration

2026-12-07. I reviewed the uncommitted `aca_state_contrast_decisions.md` and `aca_state_contrast_expectations.md`, together with `state_confounders_verified.md` and `state_contrast_feasibility.md`. I read no CMS state values.

**Verdict: approve with changes.** I accept the Conductor's changes to my design: dropping S3, adding DC, the backfill list, keeping CO, NJ, VT and WA as sensitivities, the expected-persons rule for small samples, and treating 65+ as a limitation. Make the changes below before committing.

## Required changes

1. **Data edition.** The feasibility note says the data.cms.gov monthly dataset was modified 2026-06-26, but the file on hand is dated as of 2026-05-05. Retroactive grace-period terminations appear only in restated files. Download the latest edition before running and record its md5; this is the primary data. Report the 2026-05-05 file as a sensitivity. Downloading does not mean reading values, and nobody inspects state rows until the script runs.
2. **Weak-instrument rule for S2.** Expected enrolled persons are 45 to 60 in nine states, so each split half rests on about 25 records. Register a rule: if the split-half reliability across included states is below 0.5, or the first-stage F is below 10, S2 is inconclusive whatever its interval. Report both statistics.
3. **What S2 identifies.** The model's state change correlates -0.84 with the state's 400%+ share, so S2 mainly tests the high-income gradient, not the below-400% specification. Correct the expectations. A fail low or a non-positive slope points first to the high-income response, which is hypothesis 2, not hypothesis 8. Add a descriptive regression with two components: split each state's model change into its 400%+ and below-400% contributions and regress the observed decline on both.
4. **S1 bias statement.** Two biases push R down: integrity removals during 2025 (duplicate and Medicaid-overlap enrollments; verify CMS's 2025 announcements before citing a figure) and premium growth unrelated to expiration. Say that a pass is weakened and a fail high is robust, as in the expiration contrast. Also say that S1 is effectively unblinded: the national figure, R about 2.6, is already known.
5. **Covariate sensitivity, registered with no verdict.** Run S2 with the KFF state benchmark change from 2025 to 2026 and an indicator for state-based marketplaces as covariates. The intercept absorbs only shocks that are uniform across states, and the 2026 premium increases differed by platform.
6. **Interpretation rules.** Add the likely outcomes: (a) S2 inconclusive, meaning the shape is untested and only S1 informs; (b) S1 pass with S2 inconclusive, which does not move hypothesis 8 to "not supported". Also fix the sign convention: both declines are positive proportions.
7. **All-state S1.** Report S1 for all 51 states as a descriptive figure next to the included-state S1, together with the share of enrollment excluded under each rule. CA and NY alone are large.

No parameter or default changes. D34 stays open.
