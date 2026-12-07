# Agent & Developer Working Rules (`PROMPT`)

Read `PROJECT_STATE.md` next. It is the single source of truth for the goal, the finish line and the next tasks. Read `DECISIONS.md` only when you need a ruling, and `choice_model/README.md` before editing model code. Do not read archived plans or old results memos unless a task points to them.

**Stay on the finish line.** Before starting work, name which finish-line item or next task in `PROJECT_STATE.md` it advances. If it advances none, say so and ask before doing it. A new diagnostic needs a stated stop rule: what result would close it.

## 1. Non-Negotiable Scientific & Engineering Rules

1. **Default-OFF switches + bit-identical OFF path.** Every change to empirical meaning goes behind a default-OFF `cm_params()` argument or `score_policy()` scenario field. The default `d72` path must stay bit-identical to its fixtures; frozen presets (`s14` at `aa74f84`, `p2`) are checked with the full gate suite before a release or re-baseline (D74). Add every new parameter field to `new_fields` in `choice_model/tests/test_params.R`.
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
- **`choice_model/tests/reference/` and `choice_model/tests/fixtures/`:** Frozen reference snapshots (`aa74f84`, `a6a3986`) and golden output fixtures used by `choice_model/ops/run_gates.sh` and `choice_model/tests/test_params.R` (zero git-history dependency). Do not edit unless intentionally re-baselining under a recorded decision.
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

# Routine gates: d72 default only (skips frozen-preset identity checks)
GATE_SCOPE=current bash choice_model/ops/run_gates.sh <scratch>

# Full suite before a release or re-baseline (~45 min)
bash choice_model/ops/run_gates.sh <scratch>
```
Check `rc.txt` for zero nonzero exits and that every identity step run (`ident_d72`, `projid_d72`; plus `ident_legacy`, `ident_new`, `projid` in the full suite) reports `IDENTICAL`. Add any new test file to `choice_model/ops/run_gates.sh`.
