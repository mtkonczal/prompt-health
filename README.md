<h1>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/prompt-lockup-dark.svg">
    <img src="assets/prompt-lockup.svg" alt="PROMPT" height="44">
  </picture>
</h1>

**Prompt-coded Reform Outlay Microsimulation & Policy Testbed**

PROMPT estimates what a health policy would do to coverage, premiums, employer plans and federal spending for people under 65 in the United States. It's an R microsimulation that uses public data and published research. It isn't CBO's model. Its structure started from CBO's published description of HISIM2.

PROMPT was designed and directed by Mike Konczal and vibe coded with AI agents: Claude, Gemini, Codex and DeepSeek. Baseline taxes and eligibility for Medicaid, CHIP and premium tax credits come from [PolicyEngine US](https://github.com/PolicyEngine/policyengine-us), an open-source model of US tax and benefit rules.

**Current version: 0.5.0, a public beta** (December 2026). The model and scores are the same as 0.4.4. This version adds tests against history and comparisons with other models. [What's new](WHATS_NEW.md), in plain English, and the [full changelog](CHANGELOG.md).

- [Interactive report](prompt_report.html): results, comparisons and the full methods
- [Slides](prompt_slides.html): thirteen slides on what goes in, how it runs and how it compares
- [What the model covers](docs/policies.md): every policy, beside outside estimates, with the command to rerun it
- [Results and known problems](docs/results_and_known_problems.md): which scores can be cited, and what's wrong
- [Would CBO get our number?](docs/cbo_and_our_number.html): the credits score beside CBO's, and what today's premiums would add to CBO's
- [Scorecard](docs/v05/historical_scorecard.html): does PROMPT match CBO, the real world and other models?
- [Enhanced credits case study](docs/v05/enhanced_credits_case_study.html): what drives the main score, and why it differs from CBO's
- [Comparison with other models](docs/v05/comparative_methods_reader_guide.html): PROMPT beside CBO, Urban and RAND, also as [slides](docs/v05/comparative_methods_reader_deck.html)
- [Methods](docs/methods.md): how it works, with equations and code locations
- [Roadmap](docs/roadmap.md): what comes next

## Results

| | PROMPT | CBO |
|---|---:|---:|
| Permanent enhanced credits: insured and net cost, one year, 2026 | +3.07M, $42.1B | |
| Permanent enhanced credits: insured, 2027 | +3.3M | +3.5M |
| Permanent enhanced credits: net cost, FY2027-35 | $468B | $326B |
| Credits under current law, FY2027-35 | $861B | $853B |

Permanent credits cost about 43% more here than at CBO. Higher premiums in PROMPT than in CBO's 2025 baseline explain more than half of the gap: [Would CBO get our number?](docs/cbo_and_our_number.html) Two of three tests against history fail.

Public option, CHOICE Act, Medicare for America, Medicare buy-in, MediKids and individual mandate results are drafts. Don't cite them yet.

## Running it

You need R 4.2 or later, 16 GB of memory to be comfortable, and two R packages: `install.packages(c("data.table", "Matrix"))`. Run everything from the top folder:

```bash
Rscript get_data.R small      # the population files, 76 MB; asks first (--yes skips the question)
Rscript check_setup.R         # is this computer ready?

# See the policies, then score one
OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/run_policy.R --list
OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/run_policy.R --policy=credits_permanent

# Rebuild the population files from public data, in a fresh copy (about half an hour)
Rscript get_data.R rebuild

# Rebuild the report from saved results (needs pandoc and the jsonlite package)
Rscript report/build_report.R
Rscript report/build_slides.R
```

If you were given the population files, or the download isn't available, add `--from=FOLDER`: `Rscript get_data.R small --from=FOLDER`. The folder needs `asec2026_persons_v6_areas.rds`, `asec2026_hiu_wealth_v5.rds` and `synthetic_firms_M_v6.rds`.

That score should say 3.07 million more people insured, at $42.1 billion, the first row of the results above. [Sample results](docs/sample_results.md) has the others, with run times. [Adding a policy](docs/add_a_policy.md) shows how to write your own.

Run one model process at a time on a 16 GB machine. Each needs about 8 GB.

**Using an AI assistant?** Open this folder in it and ask. It will read `AGENTS.md` for the rules and the known traps.

## Where things are

| Path | What's there |
|---|---|
| `choice_model/` | The model: settings, engine, policies, tests. [Its README](choice_model/README.md) has the map |
| `base_file/`, `tax_units/` | Build the 2026 population from the CPS ASEC |
| `results/` | Saved result tables |
| `report/` | Script and template for the report |
| `docs/` | Methods, results, policy descriptions, and the evidence behind them |
| `targets/`, `pgm_r/`, `data_pipeline/`, `hisim2_spec/` | CBO targets and supporting code. Source documents (`references/`) aren't published |
| `AGENTS.md` | Working rules and known traps, for people and AI assistants (`CLAUDE.md` points to it) |

Everything removed in 0.3.17 is at the git tag `pre-cleanup`.

## License

The code and PROMPT's own results are under the [MIT license](LICENSE): use them, change them and share them, and keep the copyright notice. Data and documents from other sources, in `targets/`, `CBO/`, `data/` and `choice_model/data/`, keep their own terms. `data/sources.csv` lists the terms for the data. Rebuilding the population files runs PolicyEngine, a separate program with its own license (AGPL).
