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

## v0.3.16 and v0.3.17: done or under way

v0.3.16 added the policy code and the report. v0.3.17 is the cleanup: one settings file, a smaller engine, tests by topic, and the old versions gone from the files. `CHANGELOG.md` has the details, and the tag `pre-cleanup` keeps everything as it was.

## v0.3.18: getting the data

Goal: after downloading the repository, one script gets everything needed.

- **Small:** download the finished population files, about 75 MB: `asec2026_persons_v6_areas.rds`, `synthetic_firms_M_v6.rds` and `asec2026_hiu_wealth_v5.rds`.
- **Full:** rebuild from raw public data. Up to about 4 GB of downloads, 6 to 7 GB of disk, and at least 40 minutes of computing.
- Both show the space, memory and time first and ask before starting. Both check each file's hash and can resume after an interruption.
- Build order: `base_file/run_base_file.R`, then reweighting, Marketplace and wealth steps, `build_v5.R`, `build_v6.R`, `choice_model/data_build/assign_rating_areas.R` and `build_synthetic_firms.R`. Source links and hashes are in the `download_info.txt` files.
- Problems to solve: CBO blocks automated downloads, so its demographic file needs a manual step. The MEPS-IC tables and rating areas were added by hand. About 2.3 GB of ACS files look unused. The PolicyEngine step needs its own Python setup.
- Record R and package versions.
- Before sharing finished files, check the terms of every source: MEPS, KFF, CMS, PolicyEngine, and IPUMS where it's used. The CPS itself comes straight from the Census Bureau. Mike decides where the files are hosted.
- Test the full rebuild in a separate folder. Never write over the current data. Compare the rebuilt files with the current ones.

Done when: a fresh copy reaches a correct score by both routes, and both reviewers pass it.

## v0.3.19: ready for someone else's AI

Goal: an AI that has just downloaded the repository can explain the model, run it and change it. Assume no person will read the code.

- An introduction in `AGENTS.md`: what the model is, what it can and can't say, and where everything lives.
- One command per policy, such as `run_policy.R --policy=choice_act`, with plain error messages.
- A setup check, and a quick example with a known answer.
- Sample results with the command that made each, run time and memory.
- A guide to adding a policy, and a list of known traps.
- A license: MIT, chosen by Mike. Data from other sources keeps its own terms.
- The test: give a fresh AI only the repository, and have it set up, reproduce a score, explain it, and run a variation. Fix whatever trips it up.

Done when: that test passes with an AI that hasn't seen the project, and both reviewers pass it.

## Waiting on Mike

- Accept or reject the Medicare for America stage 4 miss: coverage at offering firms with 1,000 or more workers is 5.2 points high.
- Supplemental coverage in the Medicare buy-in.
- When to push to GitHub, and publishing the data files. Mike chose a GitHub Release.

## Modeling, after v0.3.19

Medicare for America with a smaller response to cost; an illustrative path for years 1, 5 and 10; gradual employer response for the mandate and buy-in; a MediKids range with ages 19 to 25 shown separately.
