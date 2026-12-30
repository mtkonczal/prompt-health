# PROMPT 0.5 implementation plan

**Planning draft, December 30, 2026.** The first deliverable is a decision about what can be measured. This plan does not register any empirical test, change citation status or authorize a refit.

## What 0.5 should establish

How credible are PROMPT's estimates of coverage and federal costs under permanent enhanced credits? Show which assumptions drive the estimates, how they compare with historical evidence and how much of the difference with other models we can explain.

Use the 0.4.4 merge at `15ba1d8f1cb3af2820b9e362a46ef29a3122ef1a`, [saved results](../../results/v044/) and data-v2 as the reference. Preserve production settings, population definitions, weights, model equations, expected answers and the frozen forecasts. Use versioned inputs for historical experiments. Do not fit to other models, historical outcomes or held-out estimates. If a material defect turns up, document its reach and take any correction through the separate approval and comparison process in [AGENTS.md](../../AGENTS.md).

## Work in order

| Stage | Work and dependency | Evidence of completion |
|---|---|---|
| 1. Inventory | Check vintage, access, definitions and overlap with calibration for every proposed test. In parallel, inventory primary sources for all four models. | Feasibility table, source list and proposed test records. Flag data requiring downloads or new construction. |
| 2A. History | After owner approval of the [protocol](v05_validation_protocol.md), reproduce archived results, audit the measures and run the agreed comparisons. | After data preparation, one command must regenerate the official scorecard locally. It includes every designated test, departures, uncertainty and implications for each score. |
| 2B. Methods | Follow the [comparison plan](v05_comparative_methods.md). Work independently of the backcasts. | Source matrix, 6–8 page brief and short teaching deck with a worked example. Check citations against primary sources. |
| 3. Credits | Use A to assess assumptions and B to align comparisons. | A standalone case study leads with PROMPT's central estimates, shows sensitivities, reconciles published differences and reports residuals. |
| 4. Decide | Review the scorecard and case study together. | Rank 0.6 proposals by potential effect on coverage and cost, evidence quality and feasibility. For each, specify a test that could change our mind. |

Start with the 2025 population and price inputs, the available paid enrollment series and the pre-ARPA input gaps. By the end of stage 1, record feasibility and designate the official tests before running new scenarios against their outcomes. Do this even for episodes we expect to omit. Record prior exposure separately. Do not base inclusion on how well a prediction fits. A documented infeasibility finding satisfies the ARPA requirement if we also deliver the available evidence table and identify what is missing.

### Historical inputs need a separate setup step

The standard 0.4.4 download does not prepare the 2025 backcast. In stage 1 trace the inputs to the [population builder](../../base_file/build_2025_v6.R), [wealth builder](../../choice_model/comparisons/build_2025_wealth.R) and [backcast script](../../choice_model/comparisons/backcasts.R), including tax and eligibility inputs, plan files and CMS enrollment controls. Document lawful access, exact rebuild commands, software versions and file hashes. Test the instructions from a clean checkout before claiming reproducibility. Missing inputs must produce an explicit error or a clearly marked unavailable row, never a silent substitution of the 2026 file.

The data-v2 release has the 2026 files but not the 2025 ones. The 2025 files rebuilt for 0.4.4 are on the owner's machine, outside version control. `backcasts.R` reads them from `data/processed/base_file/`. Check these hashes before any run:

| File | SHA-256 |
|---|---|
| `asec2025_persons_v6.rds` | `a6df60a5b154f38c0cb863cda5682d08d577c8f0a789a308552eab7766d03c46` |
| `asec2025_hiu_wealth.rds` | `48724019489c9a8531ffcede3c2d68a4a7cf6e9f2bb41a526c3759773606b099` |

Reproduce the saved 0.4.4 backcast from these files first, then compare them with a clean rebuild.

## Release checks

- Give a clean checkout a source manifest, input hashes, commands, package versions, seeds where relevant and expected outputs. Follow [setup instructions](../../README.md) and the project thread limits. Keep private runs local. Only deliberately selected official release artifacts go into a new `results/v05/` directory. Do not overwrite historical tables or upload raw inputs.
- Run the fast and slow suites and the expected-answer check in [AGENTS.md](../../AGENTS.md). Verify person counts, federal ledger totals and premium convergence. Compare the 2027 files and their hashes with the [frozen record](../../results/forecasts_2027/README.md). Explain discrepancies before tagging.
- Check that all registered rows appear, including failures. Reconcile totals across the scorecard, case study, brief and slides. Separate observed evidence, assumptions and model comparisons. Keep every material caveat next to the estimate it qualifies.
- Review citation status by policy and outcome with the owner. Keep a central estimate with sensitivities where defensible. If an unresolved error or plausible sign reversal undermines it, flag that claim for review. Apply the [review trigger](v05_validation_protocol.md#when-a-miss-changes-a-claim) set before the official runs. Empirical misses alone do not block a release.

## Later work

The 30–50 page technical companion in 0.5.x expands the matrix, derivations and replication notes. Additional historical episodes are listed in the [roadmap](../roadmap.md). A new behavioral model, new policy scores and a change to the frozen 2027 forecasts are outside this release.
