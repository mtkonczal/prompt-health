# Roadmap: v0.3.16 to v0.3.19

Written December 24, 2026, for whoever picks this up with no memory of the work so far. Mike set this order. Modeling resumes after v0.3.19.

## How every version runs

1. **Start:** send the plan to both reviewers, Codex Astra and Gemini Neon. Settle disagreements before starting. If they can't agree, the majority decides and the disagreement goes in the notes to Mike.
2. **Work** in small commits. Run the fast tests after each.
3. **End:** run the fast and slow tests, then send the finished work to both reviewers. A version is done when both say PASS.
4. Commit and tag locally. Ask Mike before pushing. The GitHub repository is public and its `main` is about 40 commits behind.

Reviewers are read-only: no edits, model runs, commits or subagents. Check what they say against the code before acting on it.

Rules that hold throughout:
- Nothing is fit to CBO, Urban or RAND.
- Cleanup never changes results. Changes that move results get their own commits.
- The 2027 forecasts stay exactly as made.

The rest are in `AGENTS.md`.

**No more version locks.** Mike decided this on December 24, 2026, and both reviewers agree. The model is on its way to 1.0 and should be easy to change. Old versions live in git tags, not in the files. v0.3.17 starts by making that switch.

## v0.3.16: lock what we have

Same settings as v0.3.15, plus the policy code added since. Updated methods, README and policy page, and a new interactive report (`prompt_report.html`, built by `report/build_report.R`).

The fixes from the December 24 reviews are in, and the report has been rebuilt and checked on desktop and phone widths. The fast suite and all 13 slow tests passed on December 24, and both reviewers passed it. **Done.** Start at v0.3.17.

## v0.3.17: no more locks, then cleanup

Goal: a lean repository where every file has a use, and a model that's easy to change. Call it the cleanup, not pruning. The tag `pre-cleanup` keeps everything as it was.

**Step 1. Save today's answers first.** Write one file of expected answers, plain numbers with stated tolerances: coverage, premiums, offers and budget lines for the three citable policies, full and gradual employer response, one projected year with offers, and one case each of the public option, mandate, buy-in, MediKids and Medicare for America. Produce them from fresh runs in an empty output folder. Some scripts reuse saved results (`choice_model/breadth/06_generic_to_choice.R`, `choice_model/ops/run_m4a_stage5.sh`), which could make a broken cleanup look fine. The test must not call git or compare file hashes. Keep the accounting and convergence checks separate from these numbers.

**Step 2. Protect the 2027 forecasts.** Find the commit that made the December 11, 2026 forecasts, tag it, and confirm that tag reproduces them, with inputs and settings. Record the tag, commit, inputs and dependencies in a separate file, and leave the original forecast file untouched. Keep the predictions apart from the expected answers. If the original input files are gone, confirm the code and settings can be recovered and say which inputs are missing. If the forecasts don't reproduce for any other reason, stop and tell Mike before deleting anything.

**Step 3. Replace the locks.**
- Write one settings file with no version in its name that lists every value outright. Today's settings file says "start from the preset `v02`, then change these", and that goes away.
- The gradual employer response becomes one option in that file. It sets the yearly rate and the temporary-policy multiplier of 1 together, so nobody can set half of it.
- Show that both versions give exactly the same parameters as `v0315_literature.R` and `v0315_persistence.R`, and the same results as Step 1.
- Leave the old presets and settings files in place until the end of Step 4, because tests and runners still use them.
- Put the version number in one `VERSION` file. No version numbers in file names, tests or code. They belong only in the changelog and in records of where numbers came from.
- Start a short changelog: version, what changed, the evidence or bug behind it, and how the main results moved.
- Rewrite `AGENTS.md` to match: remove "never edit a locked config". A change to a behavioral setting needs published evidence or a bug fix, Mike's approval and a changelog entry.
- An intended change to results and its updated expected answers go in the same commit, after a reviewer checks a before-and-after comparison with the last committed answers. Cleanup commits never touch the expected answers.

**Step 4. Move the tests and runners to the new settings file, then delete the old ones.** These tests run on old settings:
- v0.2: `test_age_beta_flat`, `test_d88_hold`, `test_eo_registry`, `test_mbi_v02`, `test_medikids_v02`, `test_params`, `test_pl119_switches`, `test_po_v02`, `test_rebaseline_foundation`, `test_scenario_projected_bench`, `test_step6_wave2`, `test_v03_plumbing`
- v0.3.5 and v0.3.10: `test_joint_solver`, `test_projection_seams`, `test_projection_seams_full`, `test_v0310_plumbing`, `test_v035_plumbing`
- `test_v0315_switches` checks file hashes. Keep its switch tests and drop the hashes.
- `check_v02_fixture` calls git and hashes old code. Step 1 replaces it.
- `test_po_report` and `test_public_option_choice` fail today and are in neither suite. Fix or remove them.

Before removing a test, list what it checks and where that is now checked. Keep small made-up-data tests of switches. Expect numbers to change when a test moves to new settings; explain each change instead of just updating the expected value.

Once nothing uses them, remove the old presets, settings files and hash checks, and run both suites.

**Step 5. Cut the other ties to old work.**
- Five tests load `validation_v2/tier1_*.R`. Move what they need somewhere permanent.
- The default wealth file in `00_params.R` is `v4`; the current settings use `v5`.
- Error messages in the runners point to v0.3.10 settings.
- Git calls remain in `validation_v2/` and `pgm_r/run_pgm.R`. Some documents contain paths from Mike's computer.
- The engine reads files from `tax_units/`, `pgm_r/`, `targets/` and `references/baselines`. Trace these before moving any of those folders.

**Step 6. Review the code.** Both reviewers read the engine for errors, duplicate logic and switches nothing uses. List any error whose fix would change results, tell Mike, and leave it for after the cleanup, each fix on its own.

**Step 7. Draft the removal list,** with the reason each item is unused, and get both reviewers to agree before deleting. Candidates: reports and slides for v0.2 to v0.3.10, `results/validation_v2` (250 files), old scorecards and their report builders, superseded plans and logs in `docs/`, and `notebook_export/`. Keep the evidence behind the calibration. Ask Mike about anything that isn't clearly ours or clearly unused. `swarm_review/` is Mike's and stays out of commits.

**Step 8. Remove in batches,** fast tests after each. At the end, run the Step 1 check from fresh output, run the slow tests, and rebuild the report.

Done when: results match Step 1, no test or code depends on an old version or on git, the report builds, and both reviewers pass it. Speeding up the slow tests, about 30 minutes before this, is part of the work.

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
- A license. Mike chooses it.
- The test: give a fresh AI only the repository, and have it set up, reproduce a score, explain it, and run a variation. Fix whatever trips it up.

Done when: that test passes with an AI that hasn't seen the project, and both reviewers pass it.

## Waiting on Mike

- Accept or reject the Medicare for America stage 4 miss: coverage at offering firms with 1,000 or more workers is 5.2 points high.
- Supplemental coverage in the Medicare buy-in.
- When to push to GitHub, which license to use, and where to host the data.

## Modeling, after v0.3.19

Medicare for America with a smaller response to cost; an illustrative path for years 1, 5 and 10; gradual employer response for the mandate and buy-in; a MediKids range with ages 19 to 25 shown separately.
