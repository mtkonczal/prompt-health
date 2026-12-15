# Final review brief: v0.2.5 (Conductor, 2026-12-14)

The owner asked for a final outside review before v0.2.5 is called done. Branch: `v0.2.5-age-beta`. Commits run from `6d22ba0` through the current HEAD. To list them:

```
git log --oneline main..HEAD
git diff --stat main..HEAD
```

**Read-only. Do not run R, and do not edit or commit anything.**

## What to review

1. **Results write-up:** `results/scorecard_v025/RESULTS.md`, and the README sections "How PROMPT v0.2.5 is calibrated and tested" and "Headline scorecard".
   - Check every number against the CSVs: `results/scorecard_v025/policy_scores.csv`, `results/scorecard_v025/historical_tests.csv`, `results/validation_v2/tier2_real_world_scorecard_v025.csv`, `results/validation_v2/v025_fit/` and `results/validation_v2/prospective_2027_v025_ungraded.csv`.
   - Compare against v0.2.4 in `results/scorecard_v02/` and `results/validation_v2/*_v021*.csv`.
2. **Decision log:** `docs/v025_decisions.md`, items W1 to W17. Check that every claim is supported.
3. **Code changes:** `git diff main..HEAD -- choice_model/R choice_model/validation_v2 choice_model/tests choice_model/scorecard choice_model/run_projection.R`. Look for correctness, firewall integrity and anything output-changing that is labeled output-neutral.
4. **Sensitivities:** `results/validation_v2/v025_fit/sensitivities/`, if present when you read. Status: step and rules are done; monotone and quadratic are rerunning after solver fixes.

## Specific questions

- (a) Does the write-up overclaim anywhere? Look especially at the Tier 2 "pass" (a rerun after revision), the "Hits" list, and the statement that no CBO-fitted behavioral value remains.
- (b) Are the misses stated plainly? In particular: the enhanced-credit insured gains are now below CBO, the public option is below the Urban/RAND range, and the >400% row is further out.
- (c) Is anything in W14/W15 actually output-changing under L? The claim is that the v0.2.4 fixture stayed IDENTICAL with the switches off. The new fixture is under W16.
- (d) Owner ruling pending (W2): how the Tier 2 reruns are labeled. RESULTS.md currently uses a neutral disclosure ("reruns after a revision, not blind tests; direction preregistered") instead of a status tag. Give a final recommendation.
- (e) Anything that must be fixed before v0.2.5 is called done, as opposed to deferred to v0.3.

Reply in under about 700 words. Mark each item OK, FIX (blocking) or NOTE (non-blocking). End with a one-line verdict: ready / ready after fixes (list them) / not ready.

## Outcome

- **Gemini 4 Neon, final review:** "ready after fixes." The fixes were applied at `d91486b` (W19).
- **Gemini confirmation:** every blocking item is closed. Only W2, the owner's ruling on Tier 2 post-revision tags, remains. Verdict: "ready for v0.2.5 sign-off once the owner rules on W2."
