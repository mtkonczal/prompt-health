# Roadmap: v0.3.16 to v0.3.19

Written December 24, 2026, for whoever picks this up with no memory of the work so far. Mike set this order. Modeling resumes after v0.3.19.

## How every version runs

1. **Start:** send the plan to both reviewers, Codex Astra and Gemini Neon. Settle disagreements before starting. If they can't agree, the majority decides and the disagreement goes in the notes to Mike.
2. **Work** in small commits. Run the fast tests after each.
3. **End:** run the fast and slow tests, then send the finished work to both reviewers. A version is done when both say PASS.
4. Commit and tag locally. Ask Mike before pushing. The GitHub repository is public.

Reviewers are read-only: no edits, model runs, commits or subagents. Check what they say against the code before acting on it.

Rules that hold throughout:
- Nothing is fit to CBO, Urban or RAND.
- Cleanup never changes results. Changes that move results get their own commits.
- The 2027 forecasts stay exactly as made.

The rest are in `AGENTS.md`.

**No version locks.** Mike decided this on December 24, 2026. The model is on its way to 1.0 and should be easy to change. Old versions live in git tags, not in the files.

## v0.3.16 and v0.3.17: done

v0.3.16 added the policy code and the report. v0.3.17 is the cleanup: one settings file, a smaller engine, tests by topic, and the old versions gone from the files. `CHANGELOG.md` has the details, and the tag `pre-cleanup` keeps everything as it was.

## v0.3.18: getting the data, done

`get_data.R` fetches the finished population files or rebuilds them from public data. A rebuild in a fresh copy took about half an hour and matched today's files in every column except the run stamp. The files to publish are in `data/release/`, which isn't tracked. Until Mike uploads them as the GitHub release `data-v1`, use `--from=FOLDER`.

## v0.3.19: ready for someone else's AI

`check_setup.R`, a first-time section in `AGENTS.md`, sample results with times and memory, a guide to adding a policy, and an MIT license. Done December 24, 2026, and tagged locally as `v0.3.19`. The test was to give an AI that hasn't seen the project a fresh copy, and have it set up, reproduce a score, explain it and run a variation.

## Waiting on Mike

- Accept or reject the Medicare for America stage 4 miss: coverage at offering firms with 1,000 or more workers is 5.2 points high.
- Supplemental coverage in the Medicare buy-in.
- When to push to GitHub, and publishing the data files. Mike chose a GitHub Release, `data-v1`, from the files in `data/release/`.
- Replace two saved Medicare for America stage 3 tables (`m4a_stage3_cases.csv`, `m4a_stage3_stop_rule.csv`). Their "Employee-plus-one tier" row was saved before the engine fix in `6e11bab`. The rerun is in `choice_model/output/m4a_stage3_rerun/`.
- Whether `references/`, which includes full-text extracts of others' papers, belongs in a public repository.
- What to do with the untracked `swarm_review/` folder, and about 4 GB of old local data files.
- There is no `v0.3.18` tag, because that version's `get_data.R` had problems fixed later.

## Modeling, after v0.3.19

Medicare for America with a smaller response to cost; an illustrative path for years 1, 5 and 10; gradual employer response for the mandate and buy-in; a MediKids range with ages 19 to 25 shown separately.
