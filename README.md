# PROMPT (Prompt-coded Reform Outlay Microsimulation & Policy Testbed)

PROMPT estimates what a health policy would do to coverage, premiums, employer plans and federal spending for people under 65 in the United States. It's an R microsimulation built from public data and published research. It isn't CBO's model, and CBO hasn't reviewed it. Its structure started from CBO's published description of HISIM2.

**Current version: 0.3.18** (December 2026). [What changed](CHANGELOG.md).

- [Interactive report](prompt_report.html): results, comparisons and the full methods
- [What the model covers](docs/policies.md): every policy, beside outside estimates, with the command to rerun it
- [Results and known problems](docs/results_and_known_problems.md): which scores can be cited, and what's wrong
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

The population files in `data/processed/` are too large for the repository. `Rscript get_data.R small` fetches them (76 MB), and `Rscript get_data.R rebuild`, in a fresh copy, builds them again from public data. Then run everything from the top folder:

```bash
# Fast checks, under 30 seconds. Most don't need the population files.
bash choice_model/ops/run_fast_tests.sh

# See the policies, then score one
OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/run_policy.R --list
OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/run_policy.R --policy=credits_permanent

# Rebuild the report from saved results (needs pandoc)
Rscript report/build_report.R
```

Run at most two model processes at once on a 16 GB machine.

## Where things are

| Path | What's there |
|---|---|
| `choice_model/` | The model: settings, engine, policies, tests. [Its README](choice_model/README.md) has the map |
| `base_file/`, `tax_units/` | Build the 2026 population from the CPS ASEC |
| `results/` | Saved result tables |
| `report/` | Script and template for the report |
| `docs/` | Methods, results, policy descriptions, and the evidence behind them |
| `targets/`, `references/`, `pgm_r/`, `data_pipeline/`, `hisim2_spec/` | CBO targets, source material and supporting code |
| `AGENTS.md` | Working rules and known traps, for people and AI assistants (`CLAUDE.md` points to it) |

Everything removed in 0.3.17 is at the git tag `pre-cleanup`.
