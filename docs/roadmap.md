# Roadmap

PROMPT aims to produce independent estimates people can cite alongside CBO, Urban and RAND. We should be able to explain why we get a different answer and show what the historical evidence says about our assumptions.

[0.4.4 is the current public beta](results_and_known_problems.md). The enhanced credit scores are citable. Medicaid work requirements and redeterminations remain under review. The other policies are drafts.

## 0.5 | Historical validation and comparative methods

Start with enhanced credits. How many people gain coverage, how much does it cost, and which assumptions matter most? Keep the 0.4.4 model fixed while we answer those questions.

| Work | What readers get |
|---|---|
| [A. Historical validation](plans/v05_validation_protocol.md) | A reproducible scorecard showing successes, misses and limits on each comparison. The 2021 expansion gets an evidence table and a backcast if feasible |
| [B. Comparative methods](plans/v05_comparative_methods.md) | A sourced comparison of PROMPT, CBO's HISIM2, Urban's HIPSM and RAND's COMPARE, a short research brief and a teaching deck |
| [C. Enhanced credits](plans/v05_comparative_methods.md#c-enhanced-credits) | PROMPT's preferred coverage and cost estimates, sensitivities and a reconciliation with published estimates on comparable terms |
| [D. Research priorities](plans/v05_plan.md) | A ranked list of changes worth testing and the evidence that would justify each one |

A and B start together. C draws on both. A miss can limit what we claim about a policy. There is no minimum pass rate for releasing the model. Anyone can experiment privately without registering or publishing their runs.

The [implementation plan](plans/v05_plan.md) sets the conditions for release. The longer technical paper follows in 0.5.x. The [2027 forecasts](../results/forecasts_2027/README.md) stay frozen.

## From 0.6 to 1.0

Choose the next change based on the evidence from 0.5. Candidates include household demand, risk selection, employer offers and contributions, tax offsets and adjustment over time. Test changes separately against the frozen reference. Expand the historical record to the family glitch correction, mandate repeal and staggered Medicaid expansions, then the original ACA rollout if the inputs permit.

Before 1.0, seek outside replication and review of the methods, run instructions, empirical record and uncertainty around each citable estimate. Keep the scope of claims tied to the evidence. Follow the [project rules](../AGENTS.md) for every release.

## Questions we are carrying forward

- Check the population build for legal-status shortfalls in cells with no tagged people.
- For Medicaid work requirements, rerun Arkansas on enrollees and resolve missing survey values in the SNAP check.
- For Medicare for America, investigate the 5.2 percentage point gap at large offering firms, cost sensitivity and the path through years 1, 5 and 10.
- Test gradual employer responses for the mandate and Medicare buy-in. Supplemental coverage can reverse the buy-in premium result.
- Show ages 19 to 25 separately for MediKids.

See the [README](../README.md) for data and setup and the [cost memo](cbo_and_our_number.html) for the earlier CBO reconciliation.
