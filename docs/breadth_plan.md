# Breadth first: draft runs of several policies

December 23, 2026. The owner asked to run several different policies once before going deep on any of them, and to keep track of everything set aside. The first four have now been run: see the [results](breadth_results.md).

## Order

| | Policy | Why here | Work needed |
|---|---|---|---|
| 1 | [Individual mandate](specs/individual_mandate.md) | Tests the engine every other policy uses, and there is real evidence to check it against | Small: a new cost for being uninsured |
| 2 | [Affordable CHOICE Act](specs/public_option.md) | Outside estimates exist. Shows whether the large employer losses are real | Small: mostly existing code |
| 3 | [Medicare buy-in, 50 to 64](specs/medicare_buyin.md) | Same employer question, older workers, separate risk pool | Medium: new ages, benefits and Medicaid bar, plus the bug that zeroes some families' credits |
| 4 | [MediKids, under 26](specs/medikids.md) | Important for the report. Teaches less about the model, since sign-up rates come from published studies | Medium: ages 19 to 25, sign-up rates, research to collect |
| | *Compare the four and decide what to fix* | | |
| 5 | [Medicare for America](specs/medicare_for_america.md) | The large public option. The first four show how far to trust the employer response it depends on | Large |

Permanent enhanced credits and work requirements appear beside them for reference, from v0.3.15.

## Rules for the round

1. **Same setup for all.** v0.3.15 settings, 2026 dollars, one year, full response. This overrides the start dates in the specs.
2. **Write down what we expect before each run.**
3. **One run each, then move on.** Fix something only if the accounting breaks or the result is impossible. If the fix touches shared code, rerun every policy.
4. **Run each with employer offers fixed and with offers responding**, and split any employer loss into dropped offers and workers who leave.
5. **Every number is a draft and not for citing.** No ranking of policies by cost per person covered.
6. **Anything odd goes on the list below** with the policies it affects.

The CHOICE and buy-in drafts reuse existing policy code, which bends the "one engine" rule in the specs. That is acceptable for a draft. Whatever we keep gets rebuilt properly.

## Follow-up list

Nothing leaves this list without a result or an owner decision. Items that show up in several policies go first.

| Item | Affects | Status |
|---|---|---|
| Permanent credits cost about 40% more than CBO; about $7,900 per new enrollee against $5,370 | Credits, CHOICE, buy-in, mandate | Open. First step: same years and premium levels |
| Employer losses far above RAND's | CHOICE, buy-in, Medicare for America | [Diagnosed December 23, 2026](employer_diagnosis.md). No arithmetic error found in the employer response. Whether it should apply when the alternative improves is untested. Public data [can't test it](offer_test_plan.md): the survey would almost never detect a gradual response. Until there is firm-level evidence, show offers fixed, gradual and full |
| With credits tied to the public plan, insured falls about 1M; RAND finds a gain | CHOICE, Medicare for America | Open |
| Workers turning down an offer they still have: no evidence for how they respond to individual plan prices | All | Open |
| The public plan is sold off the exchange, which the bill doesn't allow (4.1M of the gain) | CHOICE | Confirmed: 1.6M of the 2.9M employer loss with offers fixed, 2.9M of 6.4M in all. **Fixed** and rerun (`off_exchange = FALSE`) |
| Public plan plus enhanced credits doesn't solve, on or off the exchange | CHOICE, Medicare for America | **Fixed** December 23, 2026: the solver found no exact solution, so these runs use the ten-year limits (`prem_joint_stall_tol = 1e-4`, `offer_outer_tol = 5e-4`). `test_po_enhanced.R` covers it. The cause is open: this line first blamed a 30% budget cutoff, which v0.3.15 does not have (its limit is 100% of income) |
| Premiums respond less than CBO's (3.4% against 7.6%) | All | Open. The mandate barely moves premiums (0.1%), though the buy-in moves them 6.6%. First step: compare the health costs of people the mandate adds with those already enrolled |
| Silver loading backcast fails | CHOICE, credits | Open |
| Enrollment above 400% of poverty backcast fails | Credits | Open |
| After losing Medicaid, too many people end up uninsured and too few on employer plans | Work requirements, Medicare for America | Open |
| Some offers may follow the wrong person's employer (about 1.8M people, unconfirmed) | All with employer response | Open, unmeasured |
| Buy-in: some families' credits set to zero (swarm 1A.3) | Buy-in | Done December 23, 2026 |
| Buy-in: cost-sharing help for low incomes is missing | Buy-in | Open |
| Buy-in: premium effect flips with supplemental coverage | Buy-in | Open. Owner decision on what the policy is |
| Mandate: dependents' affordability test uses one person's bronze plan | Mandate | Open, small |
| MediKids: credit savings for young singles slightly high; no Marketplace premium effect; separate CHIP share and people already eligible not shown | MediKids | Open |
| The convergence flag doesn't show when a premium hits the solver's limit | All | Open |
| Work requirements draw some people the model can't move (swarm 1A.8) | Work requirements | Open |
| $1,000 consumption floor | All | Open |
| Cell pooling (swarm 1A.5) | All | Not examined |
| Singles sharing a tax return: $1.1B range on permanent credits | Credits | Open |
| `test_po_report.R` fails | CHOICE | Open |
| `test_public_option_choice.R` fails its equal-price check, also on locked v0.3.15. Neither suite runs it | CHOICE | Open |
| No test of how `build_families` calls the EPO rule | All | Open |
| Full or gradual employer response in the ten-year path | All ten-year scores | Owner decision |
| The gradual path's speed measures ordinary changes in firms' offers, not response to a lasting policy | Ten-year scores | Open |
| Ten-year runs need looser tolerances because 2033 won't solve | Ten-year scores | Documented. Next version: fix the cause and put `esi_path` in the settings |
| MediKids with parents' plans split out can't run with `ledger_liab_once` | MediKids | Open |
| Memory per run (up to 6 GB each) | Running policies side by side | Open |
| MediKids research on children leaving private coverage | MediKids | [Started](research/medikids_signup_sources.md). Nothing found for ages 19 to 25 |
| Ten-year versions of the new policies | Report | After the comparison |
