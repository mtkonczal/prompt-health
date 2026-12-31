# Roadmap

PROMPT aims to produce independent estimates people can cite alongside CBO, Urban and RAND. We should be able to explain why we get a different answer and show what the historical evidence says about our assumptions.

[0.5.0 is the current public beta](results_and_known_problems.md). It uses the 0.4.4 model unchanged. The enhanced credit scores are citable. Medicaid work requirements and redeterminations remain under review. The other policies are drafts.

## 0.5 | Historical validation and comparative methods

**Released December 31, 2026.** We asked how many people gain coverage under enhanced credits, how much it costs, and which assumptions matter most, with the 0.4.4 model held fixed.

| Work | Result |
|---|---|
| [A. Historical validation](plans/v05_validation_protocol.md) | The [scorecard](v05/historical_scorecard.html). The 2021 expansion couldn't be simulated, so it has an evidence table |
| [B. Comparative methods](plans/v05_comparative_methods.md) | A [guide](v05/comparative_methods_reader_guide.html), [slides](v05/comparative_methods_reader_deck.html) and a [technical brief](v05/comparative_methods_brief.html) on PROMPT, CBO's HISIM2, Urban's HIPSM and RAND's COMPARE |
| [C. Enhanced credits](plans/v05_comparative_methods.md#c-enhanced-credits) | A [case study](v05/enhanced_credits_case_study.html) with sensitivities and a reconciliation with CBO |
| [D. Research priorities](plans/v05_plan.md) | A [decision memo](v05/v06_decision_memo.md) with ten ranked proposals and the evidence that would change our minds |

Still to come in 0.5.x: the longer technical paper, checks against insurers' rate filings, and more historical episodes where the data allow. The [2027 forecasts](../results/forecasts_2027/README.md) stay frozen.

## From 0.6 to 1.0

The evidence from 0.5 points first to demand and renewals below 400% of poverty. Other candidates include risk selection, employer offers and contributions, tax offsets and adjustment over time. Test changes separately against the frozen reference. Expand the historical record to the family glitch correction, mandate repeal and staggered Medicaid expansions, then the original ACA rollout if the inputs permit.

Before 1.0, seek outside replication and review of the methods, run instructions, empirical record and uncertainty around each citable estimate. Keep the scope of claims tied to the evidence. Follow the [project rules](../AGENTS.md) for every release.

## Questions we are carrying forward

- Check the population build for legal-status shortfalls in cells with no tagged people.
- For Medicaid work requirements, rerun Arkansas on enrollees and resolve missing survey values in the SNAP check.
- For Medicare for America, investigate the 5.2 percentage point gap at large offering firms, cost sensitivity and the path through years 1, 5 and 10.
- Test gradual employer responses for the mandate and Medicare buy-in. Supplemental coverage can reverse the buy-in premium result.
- Show ages 19 to 25 separately for MediKids.

See the [README](../README.md) for data and setup and the [cost memo](cbo_and_our_number.html) for the earlier CBO reconciliation.
