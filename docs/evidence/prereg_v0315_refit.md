# v0.3.15 Stage 3: rules for the candidate refit

Written December 23, 2026, 1:08 am, before any refit was run. The owner was away; every choice here is provisional.

**What was already known.** With parameters held fixed, removing the 30% rule moves permanent credits from -3.35% to -4.80% on the benchmark premium and from $41.24B to $36.22B in net cost. An older v0.3 refit without the rule gave -4.76% and $37.7B. So the direction of the result is not a surprise, and it happens to move the benchmark toward CBO. That is not a reason to adopt it. The test below does not use any policy score.

## Included in the candidate

1. `fam_split_dedupe = TRUE`: drop the family alternative that repeats another one.
2. `fam_imputed_offer_real = FALSE`: a child's own job coverage no longer bars the family from credits.
3. `ledger_liab_once = TRUE`: count each tax unit's liability once.

`single_contrib_full` stays `FALSE`. Which share is right depends on whether others in the tax unit also buy, so neither setting is a pure fix. It is reported as a range.

## The 30% rule

The rule makes any plan unavailable if its net premium is 30% of income or more. If it describes behavior, few people should be observed buying nongroup coverage above the cutoff.

**Sample:** units in the 2026 CPS base file that could buy nongroup coverage, have no employer offer and are not eligible for Medicaid. **Outcome:** share observed with nongroup coverage. **Running variable:** net price of the cheapest nongroup plan as a share of income.

**Decision:** compare take-up at 30-40% of income with take-up at 20-30%.

- At least half as high: the cutoff is rejected. The candidate uses no cutoff (`budget_frac = Inf`), and affordability works only through the log-income term already in utility.
- Less than half: the candidate keeps 30%.

A gradual cutoff is reported as a sensitivity only. There is no source for its shape.

## Refit

- Same nine household targets as v0.3 (seven Tebaldi age semi-elasticities, the CommCare take-up slope, the Tebaldi income slope) and the same three Abraham-Feldman-Graven offer elasticities.
- Same parameters (seven betas, eta, three kappas), solver, bounds and stop rules as `20_v03_fit.R`.
- `mu`, plan designs, offer persistence and every other input stay locked.
- First check: at the locked parameters, the code must reproduce the locked moments and kappas.
- One fit. If a stop rule fails, the candidate is reported as failed and no config is written.

Backcasts and policy scores are run after the fit and reported whatever they show.

## Changes after review, still before any refit

A code review found two of the fixes too crude, so both were tightened:

- With `fam_imputed_offer_real = FALSE`, the head could still take the child's job coverage for themselves alone. Those alternatives are now removed.
- `ledger_liab_once` split liability across everyone in the tax unit, including people who can't get a credit. It now splits only among credit-eligible units.

## Amendment, 1:50 am, after the first candidate was scored

**This change was made after seeing policy scores and backcasts for the no-cutoff candidate.** It breaks the "one fit" rule above, so it is recorded here.

**The problem.** Utility puts a $1,000 floor under consumption. Once a premium uses up a unit's income, a higher premium costs nothing more. The 30% rule had been hiding this. With no cutoff, a test that takes Medicaid from 12.47M single adults has 2.41M of them buying nongroup coverage, 2.33M of them at premiums above their entire income. That cut the coverage loss from work requirements from 5.27M to 4.47M.

**The change.** A plan is unavailable when its net premium is 100% of income or more (`budget_frac = 1`). This is a budget limit, not a behavioral cutoff. The observed base-year choice stays available, as before. The take-up test above still rejects 30%.

**The refit.** Same targets, parameters and stop rules. This version replaces the no-cutoff candidate whatever its scores show. Both, and the version that keeps 30%, are reported.

**Restart of the offer optimizer.** The first run of this refit failed the solver rule: the optimizer for the three kappas ended with a line-search code. Three starting points gave the same answer to seven digits. The script now restarts once from the optimizer's own answer. The rule is unchanged, and the rerun passed it with the same kappas.

## Second amendment, 5:20 am, after the second candidate was scored

**This change was also made after seeing scores.** It fixes a factual error.

**The error.** `fam_imputed_offer_real = FALSE` was meant for families whose only employer coverage is a child's own job. A code review found, and a count confirmed, that few are. Of 772 families with an imputed offer (3.5M people), 4% have a child or other dependent with their own job coverage. In 75%, the coverage comes from a family member the model holds constant who has it through their own job, usually a spouse. That is a real offer, and it should bar credits when it is affordable.

**The change.**

- `fam_imputed_offer_real` goes back to `TRUE`, as in v0.3.10.
- `fam_split_dedupe` keeps the "everyone not on Medicaid joins the employer plan" choice for these families unless it repeats another choice. The first version checked the wrong person and dropped it.

**The refit.** Same targets, parameters and stop rules, for the 100% limit and for the version that keeps 30%. Both replace the earlier versions whatever their scores show. The earlier versions are in commits `7d47ce0` to `3f04141`. The no-cutoff version was already rejected and is not refit.
