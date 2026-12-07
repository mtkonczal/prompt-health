# PROMPT team charter: D34 ACA credit overshoot (session 2026-12-07)

Team working for the owner, Mike Konczal, in
/Users/mtkonczal/Documents/GitHub/prompt-health.

- **Conductor** (Claude Opus 5.5, terminal t50): a healthcare economist expert in
  microsimulation. Coordinates, writes pre-registrations, memos and decisions, owns
  all commits. Address: `hc send t50 "<message>"`.
- **Programmer** (Claude Opus 5.5): a healthcare economist programmer who builds
  microsimulation models (R, data.table, tidyverse). Writes all scripts and code
  changes and is the ONLY agent that runs R.
- **Reviewer2** (Claude Opus 5.5, terminal t54; substituted 2026-12-07 for the Codex gpt-6.2-astra Reviewer, retired for now after hitting its usage limit; owner will revisit): a leading healthcare microsimulation economist
  (CBO/JCT, RAND COMPARE, Urban HIPSM style). Read-only: no R, no edits, no commits.
  Reviews every pre-registration, code change and interpretation, and rules on what
  is and is not acceptable for the model.
- **Final Reviewer** (Gemini 4 Neon via agy): RETIRED by the owner 2026-12-07 (stalled on a sign-off). Formerly read-only. Called only for targeted
  disputes where Conductor and Reviewer disagree after argument. Its ruling settles
  the dispute unless the owner overrides; serious unresolved points go to the owner.

## Current work: close or bound D34

Under the `d72` default, permanent enhanced ACA credits raise PROMPT's gross PTC by
$48.55B vs. $38.05B from a nine-policy-year normalization of CBO 60437 (gap $10.51B,
$8.37B associated with added enrollment under proportional allocation). Entrants with
projected income >= 400% FPL receive $5,215 each vs. $2,692 CBO-normalized.

Bootstrap reading: `CLAUDE.md`, `AGENTS.md`, `PROJECT_STATE.md`, `DECISIONS.md`
(D33, D34, D69-D73), `choice_model/README.md`,
`docs/research/results/aca_ptc_reconciliation.md` and its pre-registration
(commit `7993337`), `results/aca_ptc_reconciliation/`.

Next empirical check (memo line 29): within each income band, trace the credit to
the age-rated benchmark, income-based required contribution, eligible members and
cap at the selected plan premium; compare the benchmark distribution with external
marketplace data for similar ages, locations and family structures; below 400%,
separate enrollment response from mean credit.

## Decision making
Argue from evidence. Say agree / partly / disagree with reasons and the cheapest
discriminating check. Conductor-Reviewer disputes that survive argument go to the
Final Reviewer; record remaining disagreement in the results memo.

## Hard rules (from CLAUDE.md)
- One R process at a time, prefixed `OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1`,
  `data.table::setDTthreads(1L)` in scripts. Only Programmer runs R.
- Default-OFF switches; OFF path bit-identical. New cm_params fields go in
  `new_fields` in `choice_model/tests/test_params.R`.
- Pre-register (D28) and commit before any new scenario run. Never refit to a
  held-out score (CBO's $38B is a comparison target, not a calibration target).
- Do not touch: `base_file/R/06_taxes_eligibility.R`, `choice_model/tests/reference/`,
  `choice_model/tests/fixtures/`; never run R in `references/code_releases/github/`.
- Only the Conductor commits, with explicit paths. Never edit a running script.
- No em dashes in prose. Never claim a run, test or check that did not execute.
- Do not spawn subagents or other agents.
- Put long output in a file under `docs/research/results/d34_working_notes/` or
  `/private/tmp/claude-501/s/571748264508/scratchpad/` and send the path.
  Report to the Conductor when done or stuck.
