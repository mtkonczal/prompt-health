# Agent & Developer Working Rules (`PROMPT`)

Read `PROJECT_STATE.md` next. It is the single source of truth for the goal, the finish line and the next tasks. Read `DECISIONS.md` only when you need a ruling, and `choice_model/README.md` before editing model code. Do not read archived plans or old results memos unless a task points to them.

On `v0.2-rebaseline`, the [top-level rebaselining index](rebaselining/README.md) points to the governing memo and the active phase under D76.

**Stay on the finish line.** Before starting work, name which finish-line item or next task in `PROJECT_STATE.md` it advances. If it advances none, say so and ask before doing it. A new diagnostic needs a stated stop rule: what result would close it.

## 1. Non-Negotiable Scientific & Engineering Rules

1. **v0.2 model changes and regression fixture.** Implement approved changes in the phase named by the rebaselining memo. Test the intended behavior, accounting, and conservation. Keep a single fixture for the owner-approved v0.2 default once it is locked and replace it only under a recorded owner decision that states the reason, old and new inputs, and result differences. The archived v0.1.10 tag preserves its separate comparisons. Add new parameter fields to `new_fields` in `choice_model/tests/test_params.R`.
2. **Pre-register held-out tests and reported scores (D28, scope per D74).** Before a held-out comparison against an outside score, or a policy score meant for reporting, commit a short `*_decisions.md` and `*_expectations.md` (mechanism, not just direction) in `docs/research/`. Use dated addenda rather than rewriting. Diagnostics need no pre-registration: label them exploratory and never use them to change parameters.
3. **Never refit to a held-out score.** Report old vs. new side by side. Flag surprises and misses rather than smoothing them.
4. **Truthfulness & empirical integrity.** Never claim a run, test, or verification that did not execute. Flag any change to sample definition, weighting, deflators, units, or empirical meaning.
5. **Owner rules.** AI reviewers and peer agents advise; only the owner makes rulings recorded in `DECISIONS.md`.
6. **Writing style.** No em dashes in human-facing prose; use they/them for generic people; keep prose concise and direct.

## 2. Compute & Git Rules

- **One R process at a time, thread-pinned:** always prefix R commands with `OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1` (and `data.table::setDTthreads(1)` inside scripts). On 16 GB RAM, >3 concurrent R model processes cause heavy swapping.
- **Single checkout only (no git worktrees).** Work in `/Users/mtkonczal/Documents/GitHub/prompt-health` on `main` or a short-lived branch (`git switch -c <name>`), run gates, merge, and delete the branch.
- **Never edit a running R script** (Rscript reads incrementally and crashes with a parse error).
- **File hygiene:**
  - Never commit `.rds`, `.log`, `.txt`, `.progress`, `.time`, `.done`, or raw run `.csv` files in `choice_model/output/` (all gitignored).
  - Put markdown design docs, pre-registrations, decision logs, and result memos in `docs/research/{designs,preregistrations,decisions,results}/`, never in `choice_model/output/`.
  - Put curated headline tables in `results/`.
  - Keep `PROJECT_STATE.md` under 80 lines (overwrite in place; never append-only). Record rulings in force as one-line rows in `DECISIONS.md`; move superseded rows to the archived full log.

## 3. Do-Not-Touch & Protected Paths

- **`base_file/R/06_taxes_eligibility.R`:** The PolicyEngine cache key includes the MD5 of this file. Even a comment edit triggers a 35-minute PolicyEngine rerun.
- **`references/code_releases/github/`:** Never run R inside these clones (PGM's `.Rprofile` bootstraps `renv` into the clone). `premium-growth-model` is a live test dependency for `test_homogeneity.R` and `check_projection_identity.R`.
- **`archive/v0.1.10_fixtures/`:** Preserve archived snapshots for historical comparisons and configuration compatibility. The old test fixture and reference paths resolve to the archive. Record an owner decision before replacing a fixture for the approved v0.2 default.
- **`choice_model/analysis/archive/t9_prelude.R`:** Asserted by `choice_model/tests/test_params.R:215`.
- **`docs/research/session15/session15d_t9_report.md`:** Parsed by `choice_model/tests/test_params.R:125`.
- **`side_projects/meps_explainer/`:** Separate MEPS side project; keep out of HISIM2 state/decision logs.

## 4. Known Code & Data Traps

- **`data.table` in-place mutation:** `set(dt, j, val)` mutates columns in place, including aliased copies; use `copy()`. Inside a grouped `j`, loose vectors recycle across groups (assign to a column first).
- **`score_policy()` mutates `p` in place:** When `base_cal$p_file` is set, `elig_modifier` receives the freshly read person table without a copy. Re-read the file for a second base-state use.
- **Tax-unit key is composite:** `taxunit_ID` repeats across households (values 1..14). Always join on `(PH_SEQ, taxunit_ID)`.
- **CPS ASEC weight:** `MARSUPWT / 100`. Tax-unit `fmwt` is already in millions.
- **CBO downloads:** `cbo.gov` blocks automated fetches; manual downloads go into `manual_downloads/` and are filed in `references/` with `MANIFEST.md` updated.

## 5. Verification Gates

```bash
# Fast parameter/config check (~2s)
OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/tests/test_params.R

# Routine v0.2 gates
bash choice_model/ops/run_gates.sh <scratch>
```

Check the runner's exit status and every line of `gate_logs/rc.txt`. Phase 1 runs routine gates in both C and UTF-8 locales. Add new test files to `choice_model/ops/run_gates.sh`. Historical frozen-preset runs are available from the archive tag.
