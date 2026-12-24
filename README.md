# PROMPT (Prompt-coded Reform Outlay Microsimulation & Policy Testbed)

PROMPT estimates what a health policy would do to coverage, premiums, employer plans and federal spending for people under 65 in the United States. It's an R microsimulation built from public data and published research. It isn't CBO's model, and CBO hasn't reviewed it. Its structure started from CBO's published description of HISIM2.

**Current version: v0.3.16** (December 2026). Its settings were locked as v0.3.15; the policies it can run are newer.

- [Interactive report](prompt_report.html): results, comparisons and the full methods
- [What the model covers](docs/v0315_policies.md): every policy, beside outside estimates, with the command to rerun it
- [Release note](docs/v0315_release.md): known problems and which scores can be cited
- [Methods](docs/methods.md): how it works, with equations and code locations
- [Roadmap](docs/roadmap.md): what comes next

## Results

| | PROMPT | CBO |
|---|---:|---:|
| Permanent enhanced credits: insured, 2027 | +3.4M | +3.5M |
| Permanent enhanced credits: net cost, FY2027-35 | $462B | $326B |
| Credits under current law, FY2027-35 | $850B | $853B |
| Work requirements and redeterminations: insured, one year | -5.3M | -6.0M (sum of its parts) |

The work requirements comparison isn't independent, because the model uses CBO's loss rate. Permanent credits cost about 40% more here than at CBO. Two of three tests against history fail.

Public option, CHOICE Act, Medicare for America, Medicare buy-in, MediKids and individual mandate results are drafts. Don't cite them yet.

## Running it

The population files in `data/processed/` aren't in the repository. Version 0.3.18 will add a script to get them. With them in place, run everything from the top folder:

```bash
# Fast checks, about 20 seconds
bash choice_model/ops/run_fast_tests.sh

# Check the setup without scoring anything
OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/scorecard/run_scorecard.R --dry-run --config=choice_model/config/v0315_literature.R

# Score permanent enhanced credits
OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/scorecard/run_scorecard.R --policy=eptc_perm --config=choice_model/config/v0315_literature.R --out=choice_model/output/scores.csv --rds-dir=choice_model/output/scores

# Rebuild the report from saved results (needs pandoc)
Rscript report/build_report.R
```

Run at most two model processes at once on a 16 GB machine.

## Where things are

| Path | What's there |
|---|---|
| `choice_model/` | The model: engine (`R/`), settings (`config/`), policy scripts (`breadth/`, `scorecard/`), tests |
| `base_file/` | Builds the 2026 population from the CPS ASEC |
| `results/` | Saved result tables. Current ones: `v0315_stage3/`, `v0315_stage4/`, `breadth/` |
| `report/` | Script and template for the interactive report |
| `docs/` | Methods, results, plans and decision logs |
| `targets/`, `hisim2_spec/`, `references/`, `tax_units/`, `pgm_r/` | CBO targets, model specifications, source material and supporting code |
| `AGENTS.md` | Working rules and known traps (`CLAUDE.md` points to it) |

Older reports, slides and results for v0.2 to v0.3.10 are still in the repository. Version 0.3.17 will remove what's no longer used; everything as it stood is at the tag `pre-cleanup`.
