# Session 15 parallel-agent rules (read before doing anything)

Several agents work in this one checkout at the same time. The lead (the session that launched you) merges documentation and commits. These rules exist because the machine has 16 GB RAM and 8 cores, and because Rscript reads a script as it runs.

## Read first
1. `PROGRESS_PLAN.md`: section 0, section 6 (decisions D1-D19), section 7, section 9 (gotchas).
2. `second_next_steps.md`: section 0 "Working rules (all mandatory)" and the task you were given.
3. `DeepSeek_second_round.md` (what session 14 did and its numbers).
4. `choice_model/README.md`: only the sections your task names.
5. Global conventions: R with data.table or tidyverse, explicit namespacing, comments on the economics, no em dashes in prose, never claim to have run anything you did not run.

## Resource rules (mandatory)
- Every R command: `OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1`, run from the project root.
- **At most ONE R process of yours at a time**, and no parallel workers inside it beyond 2. Three agents are working at once, so the machine can take about 3 model processes in total.
- Run anything that may take over about 2 minutes with the Bash tool's `run_in_background: true`, write a progress file, and wait for the completion notice. Do not poll or sleep.
- Profile one calibration/iteration before any long run. The singles setup takes about 2 s; the families setup and the premium loop are the expensive parts.
- Never run R inside `references/code_releases/github/*`. Never edit `base_file/R/06_taxes_eligibility.R`. Do not touch the MEPS side project (`scratch/meps_explainer/*`, `MEPS_explainer.html`).
- **Do not change `spend_scale`'s default** (owner decision D1). Task 6 may build the replacement behind a switch and report; it must not flip the default.

## Shared-code rules
- Do not edit a script that another agent's R process may be running. New analysis scripts: create new files with a unique name (prefix with your task id, e.g. `choice_model/analysis/t2_cost_match.R`).
- Changes to shared model code (`choice_model/R/*.R`) must be small, additive, behind a new switch that defaults to OFF, and must leave current defaults bit-identical. Verify with `choice_model/tests/check_defaults_identity.R` (see its header) against a `git archive HEAD choice_model/R` copy taken BEFORE your edits, and `Rscript choice_model/tests/test_core.R`. Another agent may have a different switch edited in the same file; edit only your own hunks using targeted Edit calls, never rewrite a whole shared file, and re-read the region just before editing.
- Name new switches with a `HISIM_` environment variable and a `cm_params()` field, as the existing ones do.

## Do NOT
- Do not `git commit`, `git add`, or push. The lead commits.
- Do not edit `PROGRESS_PLAN.md`, `timeline.md` or `choice_model/README.md` (the lead merges them, to avoid write collisions).

## Deliverables (every agent)
Write ONE report file, `choice_model/output/session15_<taskid>_report.md`, containing:
1. What you did and why (goal, assumptions, approach).
2. Every run: command, start/end time, wall time, whether it was avoidable. (For the timeline log.)
3. Results tables: model vs CBO, with every difference explained or flagged.
4. Every decision you made (so the lead can record it as "DECIDED (AI, delegated)" with reasons) and each thing that **changes empirical meaning**, flagged.
5. Files created or changed (paths), and the exact commands to reproduce.
6. What is still open.
Also save raw outputs (CSV) under `choice_model/output/` with a `s15_<taskid>` tag in the filename. Final chat reply: five lines at most, pointing at the report. Never claim to have run something you did not.
