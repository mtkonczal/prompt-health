# Repository Cleanup & AI Ergonomics Plan (`cracking_HISIM2`)

**Date:** 2026-12-01
**Scope:** Workspace audit, file categorization, target directory and documentation architecture, token-overhead analysis, and a safe staged migration checklist.
**Constraint respected:** Read-only audit; no existing project files were modified, moved, or deleted.

---

## Executive Summary

`cracking_HISIM2` has a disciplined modeling core (`base_file/R/`, `choice_model/R/`, `choice_model/tests/`, `tax_units/`, `targets/`, `hisim2_spec/`), strong reproducibility habits (pre-registration commits, bit-identity gates), and a well-curated `references/` library. However, eight days of rapid multi-agent iteration have produced severe structural sprawl and context bloat:

- **No root `README.md` or `AGENTS.md`.** Instead, the repository root contains **20 loose `.md` and `.html` files** (1.04 MB), including three competing handoff documents (`PROGRESS_PLAN.md`, `pick_back_up_sunday.md`, `second_next_steps.md`) and 11 standalone HTML memos/checkpoints.
- **Monolithic append-only docs crush AI context windows.** `PROGRESS_PLAN.md` (191.8 KB, ~48.0k tokens), `choice_model/README.md` (169.2 KB, ~42.3k tokens), and `timeline.md` (52.5 KB, ~13.1k tokens) total **413.5 KB (~103.4k tokens)** on their own. Bootstrapping a new session with the currently recommended handoff files consumes **~115k tokens** before reading a single line of R code.
- **1,982 files are tracked in git, 68% of them inside `choice_model/output/` (1,354 tracked files).** That single flat directory holds 1,376 files (257 MB): 733 CSVs, 257 `.log` files, 137 `.txt` files, 96 `.rds` binaries (110 MB tracked, including an **81.2 MB** `p5_medikids_stage2_batch_2026-11-30.rds`), 89 markdown reports/designs (1.06 MB), 32 `.progress` files, 13 `.sh` scripts, and 10 `done`/`DONE` markers.
- **`.git/` is 142 MB** (mostly five tracked `.rds` files totaling ~109 MB plus `pgm_r/pgm_replication_report.html` at 2.1 MB).
- **Significant local disk duplication:** `data/processed/analysis_cache/` (59 MB) contains exact duplicates of 8 `.rds` files in `choice_model/output/` with **zero code references**; `data/processed/base_file/` (1.1 GB) retains 9 full build chains including 6 noise-seed runs (`s507h`–`s509p`, ~600 MB) and `chk` (~100 MB).
- **Hidden test dependencies exist on archived/output paths** (`choice_model/tests/test_params.R:125` reads `choice_model/output/session15d_t9_report.md`; line 215 asserts `choice_model/analysis/archive/t9_prelude.R` exists; `run_gates.sh` archives `choice_model/R` from commit `aa74f84`). Any cleanup must preserve or explicitly update these before moving files.

Executing the staged plan below reduces AI session bootstrap overhead by **~94%** (from ~115k tokens to ~6.7k tokens), trims tracked files from **1,982 to ~350–450**, reclaims **~900 MB** of regenerable/duplicate local data if desired, and gives outside researchers a clean, legible entry point without losing git history or breaking any gate.

---

## 1. Full Workspace Inventory

### 1.1 Top-Level Disk & Git Footprint

| Path | Disk Size | Git-Tracked Files | Untracked / Ignored | Notes |
|---|---:|---:|---:|---|
| `data/` | 4.0 GB | 26 (`download_info.txt`) | Gitignored (`raw/` 2.8G, `processed/` 1.2G) | `processed/base_file/` 1.1G; `analysis_cache/` 59M (unused duplicate) |
| `base_file/` | 905 MB | 116 | `.venv/` (~900M ignored), `output/s50*` (108 untracked) | Core pipeline `R/` (29 files) + `output/` (186 files: 78 tracked, 108 untracked) |
| `choice_model/` | 259 MB | 1,514 | 22 ignored `.rds` in `output/` | **`output/` alone is 257 MB and 1,354 tracked files** |
| `references/` | 175 MB | 177 | PDFs/XLSX/ZIPs & `github/` clones ignored | Well-indexed (`MANIFEST.md`, `reading_notes/SYNTHESIS.md`); ~3.5M tracked HTML snapshots |
| `.git/` | 142 MB | — | 316 commits | Inflated by 5 tracked `.rds` blobs (~109 MB) + `pgm_replication_report.html` (2.1 MB) |
| `tax_units/` | 47 MB | 29 | `output/*.rds` ignored | Clean standalone R port of CBO tax-unit builder |
| `scratch/` | 5.1 MB | 57 | 53 untracked, 7 ignored | `meps_explainer/` (4.1M, 37 tracked) + 48 untracked Dec 1 noise/v5a logs & markers |
| `pgm_r/` | 2.3 MB | 24 | — | `pgm_replication_report.html` is 2.1 MB (regenerable from `.qmd`) |
| `targets/` | 2.0 MB | 5 | — | `coverage_targets_long.csv` (1.66M), `checks.csv` (343K) |
| `hisim2_spec/` | 488 KB | 6 | — | Clean spec docs + `02_employer_variables.csv` (402K) |
| `data_pipeline/` | 8 KB | 2 | — | IPUMS CPS extraction helper |
| `manual_downloads/` | 0 B | 0 | Gitignored empty dropbox | Used for manual CBO downloads |
| Root files (`.md`, `.html`, `.gitignore`) | 1.05 MB | 19 | 2 untracked (`index.html`, `medikids_memo.html`) | **Zero `README.md` or `AGENTS.md`**; 9 `.md` + 11 `.html` loose files |
| **Total** | **~5.5 GB** | **1,982** | **~163 untracked** | |

### 1.2 Top-Level Loose Documents & Monolithic Docs (Token Overhead)

Token estimates use the standard ~4 characters/token heuristic for English/Markdown/HTML.

| File | Bytes | Lines | Est. Tokens | Git Status | Role / Currency |
|---|---:|---:|---:|---|---|
| `PROGRESS_PLAN.md` | 191,809 | 685 | ~47,950 | Tracked | Monolithic living plan + handoff + D1–D63 + session log |
| `checkpoint_2026-11-26.html` | 181,834 | 915 | ~45,460 | Tracked | Superseded Nov 26 checkpoint (v5) |
| `choice_model/README.md` | 169,205 | 1,473 | ~42,300 | Tracked | Append-only lab notebook (Sessions 1–15d, Phases 1–3) |
| `waiting-on-you.html` | 90,554 | 747 | ~22,640 | Tracked | Owner decision dashboard (tabs 1–7, largely superseded) |
| `hisim2_assessment_memo.html` | 62,393 | 985 | ~15,600 | Tracked | Nov 27 project assessment memo |
| `checkpoint_2026-11-25.html` | 55,949 | 570 | ~13,990 | Tracked | Superseded Nov 25 checkpoint |
| `panel_of_AI_signoff.html` | 54,772 | 1,006 | ~13,690 | Tracked | Nov 27 five-AI fork-in-the-road sign-off |
| `timeline.md` | 52,518 | 314 | ~13,130 | Tracked | Append-only session timing & cost log |
| `othermodelestimates.html` | 47,310 | 474 | ~11,830 | Tracked | HTML rendering of `references/other_model_estimates.md` |
| `MEPS_explainer.html` | 44,342 | 545 | ~11,090 | Tracked | Separate MEPS side project |
| `index.html` | 42,741 | 515 | ~10,690 | **Untracked** | Current HISIM2 Replica Overview (Nov 30) |
| `medikids_memo.html` | 41,623 | 453 | ~10,410 | **Untracked** | Current MediKids First Score memo (Nov 30) |
| `deepseekthoughts.html` | 39,976 | 412 | ~9,990 | Tracked | Nov 25 DeepSeek health-spending audit |
| `hisim2_overview.html` | 32,773 | 415 | ~8,190 | Tracked | Early Nov 24 overview (superseded by `index.html`) |
| `NewPath.md` | 25,499 | 191 | ~6,370 | Tracked | Plan of record (Nov 27) |
| `investigate_gap.md` | 22,680 | 215 | ~5,670 | Tracked | Nov 25 manual for D1 health-spending gap (resolved) |
| `pick_back_up_sunday.md` | 19,748 | 84 | ~4,940 | Tracked | Nov 29–30 handoff & working rules (partially superseded) |
| `DeepSeek_second_round.md` | 12,243 | 183 | ~3,060 | Tracked | Nov 26 DeepSeek memo on Medicaid/off-exchange |
| `PROJECT_STORY.md` | 10,766 | 94 | ~2,690 | Tracked | Narrative arc of the project (Nov 28) |
| `second_next_steps.md` | 10,211 | 130 | ~2,550 | Tracked | Superseded Nov 26 handoff for Session 15 |
| `session15_agent_rules.md` | 3,730 | 37 | ~930 | Tracked | Superseded Session 15 parallel-agent rules |
| **Subtotal (root + `choice_model/README.md`)** | **1,200,643** | **9,888** | **~300,150** | | Plus **1,058,651 B (~265k tokens)** across 89 `.md` files in `choice_model/output/` |

### 1.3 Detailed Breakdown of Problem Hotspots

1. **`choice_model/output/` (1,376 files; 1,354 tracked; 257 MB)**
   - **By extension:** 733 `.csv` (5.4 MB), 257 `.log` + 137 `.txt` + 32 `.progress` + 13 `.sh` + 6 `.time` + 10 `done`/`DONE` (2.4 MB combined), 89 `.md` (1.06 MB), 96 `.rds` (~248 MB total: 110 MB tracked, ~138 MB ignored), 2 `.png`, 1 `.DS_Store`.
   - **Tracked giant `.rds` files (should never have been committed):**
     - `p5_medikids_stage2_batch_2026-11-30.rds` — **81.2 MB** (tracked!)
     - `s15_t7a_units_20261127_002018.rds` — **10.4 MB** (tracked)
     - `s15_t7c_decomp_rev.rds` & `s15_t7c_decomp_fwd.rds` — **13.1 MB** combined (tracked)
     - `s15_t7a_entrant_units_20261127_002045.rds` & `..._002131.rds` — **8.9 MB** combined (tracked, identical size)
   - **Subdirectories:** `logs/` (93 files, 524 KB), `s15_t5_emp_v1_65plus/` (40 KB), `p5_medikids_stage1_batch_742c6a4_2026-11-30_120758/` (556 KB), `p5_medikids_stage1_v5a_batch_64abbb5_2026-12-01_123915/` (536 KB), and 6 noise-seed batch dirs `p5_medikids_noise_s50{7,8,9}{h,p}_batch_777fa0e_*` (216 KB each, all tracked).
   - **Mixed concerns:** Authoritative design docs (`p5_medikids_stage2_design.md`), pre-registrations (`p3_preregistration.md`, `p5_medikids_stage1_prereg.md`), decision logs (`p4_t2a_decisions.md`), and final result memos (`p5_medikids_stage1_results.md`) live in the exact same flat folder as throwaway `.progress`, `.log`, and `.time` files.

2. **`choice_model/analysis/` (86 tracked files; 856 KB)**
   - Contains 75 top-level `.R`/`.sh` files spanning Sessions 5–15d (`fit_joint.R`, `premium_gap.R`, `t2_cost_match.R` through `t8d_run_offers.sh`) and NewPath Phases 2–5 (`p2_*`, `p3_*`, `p4_*`, `p5_*`), plus 11 files already in `choice_model/analysis/archive/`.
   - **68 scripts** hardcode `choice_model/output/...` paths.
   - Contains one explicitly temporary script: `scratch_p4_t3d_convdiag.R`.

3. **`scratch/` (117 files; 57 tracked, 53 untracked, 7 ignored; 5.1 MB)**
   - **MEPS side project:** `scratch/meps_explainer/` (4.1 MB, 37 tracked files including 1.4 MB of PNG charts) paired with root `MEPS_explainer.html`. `pick_back_up_sunday.md` explicitly notes this is a separate side project to keep out of `PROGRESS_PLAN.md` and `timeline.md`.
   - **Untracked Dec 1 run debris (48 files):** `anch_*.log`, `build_*.log`, `chain_*.log`, `noise_s50*`, `v5a_*.log`, `*_done` flags, and wrapper scripts (`run_anchors_pair.sh`, `run_v5a_gates.sh`).
   - **Tracked one-off scripts & notes:** Nov 25 NHEA/age-sex scripts (`analyze_2015_nhea.R`, etc.), Dec 1 `d37b_diag*.R`, `noise_analysis.R`, `neon_brief_medikids_2026-11-30.md`.

4. **`base_file/output/` (186 files; 78 tracked, 108 untracked)**
   - 43 root diagnostic CSVs + `build_info.txt` + `wealth_impute.log` + `logs/` (1 file).
   - 8 variant subdirectories of 18 files each (96 KB each): `chk/` and `v5a/` are tracked; `s507h/`, `s507p/`, `s508h/`, `s508p/`, `s509h/`, `s509p/` (108 files) are untracked noise-benchmark outputs.

5. **`data/processed/` (1.2 GB, gitignored)**
   - `data/processed/analysis_cache/` (59 MB): **8 `.rds` files duplicated verbatim from `choice_model/output/`**, with **zero** references anywhere in `base_file/`, `choice_model/`, or `scratch/`.
   - `data/processed/base_file/` (1.1 GB): Holds `v0`–`v4`, `v4_v5a`, `v4_chk`, and 6 noise-seed chains (`v2`–`v4` for `s507h`–`s509p`). The 7 non-production variants (`chk`, `s507h`–`s509p`) consume **~700 MB** of local disk.

6. **`.gitignore` Gaps**
   - Current `.gitignore` (48 lines) handles `data/**`, `.venv/`, `tax_units/output/*.rds`, `references/**/*.pdf|xlsx|xls|zip`, `references/code_releases/github/`, and narrow globs for `p4_offer_drop_*`, `p3_*`, `p4_t3d_*.rds`.
   - **Missing patterns:**
     - `choice_model/output/*.rds` (or blanket `*.rds` in `choice_model/output/` with explicit `!` allowlist if any small `.rds` must be tracked)
     - `choice_model/output/**/*.log`, `*.progress`, `*.time`, `*.done`, `DONE`
     - `base_file/output/s50*/`, `base_file/output/chk/`, `base_file/output/logs/`
     - `scratch/*.log`, `scratch/*_done`, `scratch/anch_last.csv`
     - `pgm_r/pgm_replication_report.html` (regenerable 2.1 MB Quarto output)

---

## 2. Four-Bucket File Categorization

### (a) Canonical Active Code, Data & Docs (Keep in Primary Working Tree)

| Component | Paths | Purpose |
|---|---|---|
| Base-file pipeline | `base_file/R/`, `base_file/run_*.R`, `base_file/policyengine/{README.md,requirements.txt,run_pe.py}`, `base_file/README.md`, `base_file/v5_dual_decisions.md` | Builds `asec2026_persons_v4[_v5a].rds` and `asec2026_hiu_wealth_v4[_v5a].rds` |
| Base-file diagnostics | `base_file/output/*.csv`, `base_file/output/build_info.txt`, `base_file/output/v5a/` | Active v4 and v5a validation tables |
| Choice-model engine | `choice_model/R/` (27 files), `choice_model/run_{singles,families,combined,projection}.R`, `choice_model/config/`, `choice_model/data/`, `choice_model/data_build/`, `choice_model/validation/`, `choice_model/ops/run_gates.sh` | Core nested logit / GNL / employer-offer / scenario / MediKids model |
| Choice-model test suite | `choice_model/tests/` (32 files) | Bit-identity and unit gates (`run_gates.sh`) |
| Active Phase 5 analysis | `choice_model/analysis/p5_medikids_*.R`, `choice_model/analysis/p5_kids_count_gate.R`, `choice_model/analysis/p5_mbk_avail_classify.R`, `choice_model/analysis/p5_stage2_arms.R`, `choice_model/analysis/p4_t2b_anchors.R` | Active MediKids Stage 1/2, v5a, and seed-noise runners |
| Upstream modules | `tax_units/` (excl. `.rds`), `targets/`, `pgm_r/` (excl. 2.1 MB `.html`), `data_pipeline/`, `hisim2_spec/` | Tax units, CBO targets, PGM replication, IPUMS script, HISIM2 spec |
| Canonical local data (gitignored) | `data/raw/`, `data/processed/base_file/*_v4.rds`, `data/processed/base_file/*_v4_v5a.rds`, `data/processed/health_spending/`, `data/processed/choice_model/`, `data/processed/cps/` | Active model inputs |
| Active public/owner HTML briefs | `index.html`, `medikids_memo.html` (move to `reports/` or keep `index.html` at root if served via `.claude/launch.json`) | Current overview and MediKids memo |
| Active plan of record | `NewPath.md` (move to `docs/NewPath.md` or link from root `README.md`) | Governing architectural plan |

### (b) Reference Materials to Keep Organized

| Paths | Status | Action |
|---|---|---|
| `references/MANIFEST.md`, `references/reading_notes/` (incl. `SYNTHESIS.md`), `references/text_extracts/` | Well-structured | Keep in place; update `MANIFEST.md` date when adding sources |
| `references/model_docs/`, `references/baselines/`, `references/cost_estimates/`, `references/single_payer_public_option/`, `references/external/` | Organized; binaries already gitignored | Keep in place; optionally gitignore future raw `.html` webpage dumps if `reading_notes/` captures them |
| `references/code_releases/` (incl. gitignored `github/`) | **Live test dependency** (`premium-growth-model` macro CSV used by `check_projection_identity.R` and `test_homogeneity.R`) | Keep in place; document this test dependency in `AGENTS.md` |
| `references/{other_model_estimates,score_matching_inventory,medicaid_chip_takeup_sources}.md` | High-value synthesis notes | Keep in `references/` |

### (c) Historical / Superseded Logs, Checkpoints & Side Projects (Archive, Don't Delete)

Move to `docs/archive/` (or `archive/` for code/side-projects) via `git mv` so full provenance and git blame are preserved without cluttering the root or AI context:

| Category | Specific Files | Destination |
|---|---|---|
| Superseded root handoffs & rules | `pick_back_up_sunday.md`, `second_next_steps.md`, `session15_agent_rules.md`, `investigate_gap.md`, `DeepSeek_second_round.md`, `PROJECT_STORY.md` | `docs/archive/handoffs/` (keep `PROJECT_STORY.md` in `docs/PROJECT_STORY.md` for human readers) |
| Monolithic session logs | `PROGRESS_PLAN.md` (after extracting active state & decisions), `timeline.md`, `choice_model/README.md` (sessions 1–15d lab notebook) | `docs/archive/logs/PROGRESS_PLAN_v1_2026-12-01.md`, `docs/archive/logs/timeline_s1_p5.md`, `docs/archive/logs/choice_model_lab_notebook_s1_p3.md` |
| Dated/superseded root HTML | `checkpoint_2026-11-25.html`, `checkpoint_2026-11-26.html`, `waiting-on-you.html`, `hisim2_assessment_memo.html`, `hisim2_overview.html`, `othermodelestimates.html`, `panel_of_AI_signoff.html`, `deepseekthoughts.html` | `reports/archive/` |
| MEPS side project | `MEPS_explainer.html`, `scratch/meps_explainer/` (37 tracked files, 4.1 MB) | `side_projects/meps_explainer/` (or extract to a separate repo) |
| Phase 1–5 design, prereg & result `.md` files | 89 `.md` files currently in `choice_model/output/` (`p1_*`, `p2_*`, `p3_*`, `p4_*`, `p5_*`, `session15*`) | `docs/research/{preregistrations,designs,results,session15}/` *(after updating `choice_model/tests/test_params.R:125`!)* |
| Historical analysis scripts | `choice_model/analysis/t2_*`–`t8d_*`, `p2_*`, `p3_*`, `p4_*` (except active `p4_t2b_anchors.R`), `fit_*.R`, `premium_gap.R`, `medicaid_outside_diagnosis.R`, `scratch_p4_t3d_convdiag.R` | `choice_model/analysis/archive/session15/`, `choice_model/analysis/archive/phase2_4/` |
| Useful diagnostic scratch scripts | `scratch/d37b_*.R`, `scratch/noise_analysis.R`, `scratch/noise_pairs_check.R`, `scratch/neon_brief_medikids_2026-11-30.md`, `scratch/analyze_*.R` | `choice_model/analysis/archive/scratch_diagnostics/` |

### (d) Regenerable Outputs & Ephemeral Logs (Gitignore + Untrack / Delete Locally)

| Category | Specific Paths | Size / Count | Action |
|---|---|---|---|
| Tracked large `.rds` in `choice_model/output/` | `p5_medikids_stage2_batch_2026-11-30.rds` (81.2M), `s15_t7a_*` (19.3M), `s15_t7c_*` (13.1M), small batch `arm_*.rds` | 96 files (~110 MB tracked, ~138 MB ignored) | `git rm --cached` + gitignore `choice_model/output/**/*.rds`; keep locally or delete older `s15_*`/`p4_offer_drop_*` once unneeded |
| Ephemeral run logs & markers in `choice_model/output/` | `*.log` (257), `*.txt` (137), `*.progress` (32), `*.time` (6), `*.done` / `DONE` (10), `logs/` (93), `*.sh` (13) | ~548 files (2.4 MB) | `git rm --cached` + gitignore; delete `.progress`/`.time`/`done` locally |
| Historical CSV outputs in `choice_model/output/` | 733 CSVs from Sessions 5–15d and Phases 1–4 (`premium_gap*`, `fit_joint*`, `fit_offers*`, `s15_*`, `p4_*`) | 733 files (5.4 MB) | Keep only canonical summary CSVs (e.g., Phase 5 MediKids batch tables + headline projection CSVs) in `results/tables/`; untrack & gitignore raw run CSVs in `choice_model/output/` |
| Untracked scratch logs & markers | `scratch/*.log`, `scratch/*_done`, `scratch/anch_last.csv`, `scratch/pdf_cites_for_review.txt`, `scratch/run_*.sh` | 53 untracked files | Delete logs/markers; gitignore `scratch/*.log`, `scratch/*_done` |
| Duplicate `analysis_cache/` | `data/processed/analysis_cache/` (8 `.rds` files) | 59 MB | Delete locally (exact duplicates of `choice_model/output/`, 0 code references) |
| Ephemeral `base_file` build variants | `base_file/output/{chk,s507h..s509p}/` (126 files) & `data/processed/base_file/*_{chk,s507h..s509p}.rds` (~700 MB) | 126 files + ~700 MB | Gitignore `base_file/output/s50*/` and `chk/`; untrack `chk/`; optionally delete `s50*` and `chk` `.rds` once D63 noise benchmark is closed |
| Regenerable 2.1 MB HTML report | `pgm_r/pgm_replication_report.html` | 2.1 MB (tracked) | `git rm --cached` + gitignore (rebuilt via `quarto render pgm_r/pgm_replication_report.qmd`) |
| OS cruft | `.DS_Store` (6 copies across tree) | ~60 KB | Ensure untracked (already in `.gitignore`) and delete locally |

---

## 3. Target Directory Structure & AI-Ergonomic Documentation Architecture

### 3.1 Target Directory Layout

Core code paths (`base_file/R/`, `choice_model/R/`, `choice_model/tests/`, `choice_model/ops/`, `tax_units/`, `targets/`, `hisim2_spec/`, `references/`) stay at their exact current paths so zero pipelines, imports, or `git archive aa74f84 choice_model/R` break.

```text
cracking_HISIM2/
├── README.md                     # [NEW, ~4 KB] Outside-researcher & quickstart entry point
├── AGENTS.md                     # [NEW, ~4 KB] Hard AI/developer working rules, gates, gotchas (CLAUDE.md -> symlink)
├── PROJECT_STATE.md              # [NEW, ~5 KB] Capped (<150 lines) current status, active phase, open decisions
├── DECISIONS.md                  # [NEW, ~9 KB] Compact structured table of D1–D63+ with links to full memos
├── .gitignore                    # [UPDATED] Blocks *.rds, *.log, *.progress, noise runs, scratch logs
│
├── base_file/                    # Canonical base-file pipeline (R/, policyengine/, run_*.R, README.md, output/ [v4 & v5a CSVs only])
├── choice_model/
│   ├── README.md                 # [REWRITTEN, ~4 KB] Architecture, entry points, cm_params() switch table, test commands
│   ├── R/                        # Core engine (UNCHANGED paths for git archive aa74f84 compatibility)
│   ├── config/                   # s14.R, configA.R
│   ├── data/                     # Small tracked lookup CSVs (CMS PY2026 designs, KFF EHBS)
│   ├── data_build/               # exchange_puf_2026.R
│   ├── ops/                      # run_gates.sh
│   ├── tests/                    # 32 unit & bit-identity tests
│   ├── validation/               # validate.R, credit_check.R, diagnose_esi.R, oep_2025_2026_change.R
│   ├── analysis/                 # Active Phase 5 runners + archive/{session15,phase2_4,scratch_diagnostics}/
│   └── output/                   # Gitignored machine outputs (CSVs, RDS, logs) — never tracked by default
│
├── tax_units/                    # CBO tax-unit builder in R
├── targets/                      # CBO coverage targets & checks
├── pgm_r/                        # CBO Premium Growth Model in R (source + .qmd; .html gitignored)
├── data_pipeline/                # IPUMS CPS extraction script
├── hisim2_spec/                  # HISIM2 formal specification
├── references/                   # Curated CBO docs, reading_notes/, text_extracts/, code_releases/
│
├── docs/
│   ├── NewPath.md                # Governing architectural plan (moved from root)
│   ├── PROJECT_STORY.md          # Narrative overview (moved from root)
│   ├── research/                 # Tracked markdown artifacts moved out of choice_model/output/
│   │   ├── preregistrations/     # p3_preregistration.md, p5_medikids_*_prereg.md, etc.
│   │   ├── designs/              # p2_design.md, p4_design.md, p5_medikids_*_design.md, etc.
│   │   ├── decisions/            # p4_t2*_decisions.md, p4_t3a_decisions.md, etc.
│   │   ├── results/              # p5_medikids_*_results.md, p4_*_results.md, p1_refresh_report.md, etc.
│   │   └── session15/            # session15*_report.md (update test_params.R:125!)
│   └── archive/
│       ├── handoffs/             # pick_back_up_sunday.md, second_next_steps.md, session15_agent_rules.md, etc.
│       └── logs/                 # PROGRESS_PLAN_v1_2026-12-01.md, choice_model_lab_notebook_s1_p3.md, timeline_s1_p5.md
│
├── results/                      # [NEW] Curated, tracked headline tables (e.g., MediKids Stage 1/2/v5a summary CSVs & tables.md)
├── reports/                      # Public/owner HTML briefs (index.html, medikids_memo.html) + archive/ (8 historical HTMLs)
├── reviews/                      # Independent review reports (e.g., 2026-12-01_neon_review/)
├── side_projects/
│   └── meps_explainer/           # Isolated MEPS_explainer.html + scratch/meps_explainer/
├── data/                         # Gitignored raw/ and processed/ (download_info.txt tracked)
├── manual_downloads/             # Gitignored dropbox for manual CBO downloads
└── scratch/                      # Gitignored ephemeral scripts/logs (no tracked files)
```

### 3.2 Lean AI-Ergonomic Entry-Point Architecture

To eliminate context bloat permanently, enforce a **four-file bootstrap contract** with hard size caps:

1. **`README.md` (~3.5–4 KB, <120 lines)** — *For outside researchers and first-time visitors.*
   - What the project is (an open R replica of CBO's HISIM2 microsimulation model), honest validation status (what matches CBO, what misses, and why dollar tables remain unpublishable under D34), repository map, prerequisites (R packages, PolicyEngine `.venv`, data provenance), and 3-command quickstart.
2. **`AGENTS.md` (+ `CLAUDE.md` symlink, ~4–5 KB, <130 lines)** — *Auto-loaded operational rules for AI sessions.*
   - Consolidates `pick_back_up_sunday.md` §1–2 and `PROGRESS_PLAN.md` §9:
     - Default-OFF switch discipline & bit-identity gate (`bash choice_model/ops/run_gates.sh`, reference commit `aa74f84`).
     - Pre-registration protocol (D28): commit `decisions` + `expectations` before running scenarios; use dated addenda.
     - Compute constraints: 1 R process at a time, `OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1`, single checkout (no worktrees).
     - Do-not-touch list (`base_file/R/06_taxes_eligibility.R` triggers 35-min PE rerun; never run R inside `references/code_releases/github/`).
     - Known traps (`data.table::set()` in-place mutation, `(PH_SEQ, taxunit_ID)` composite key, `new_fields` in `test_params.R`).
     - File hygiene rule: never commit `.rds`, `.log`, `.progress`, or raw run CSVs; put prose reports in `docs/research/`, never `choice_model/output/`.
3. **`PROJECT_STATE.md` (~5 KB, hard cap 150 lines)** — *Replaces `PROGRESS_PLAN.md` §0–§7.*
   - **Overwrite-in-place, never append-only.** Contains: Current Phase & Latest Commit, Active Switches Table (condensed from `pick_back_up_sunday.md` §3), Open Owner Decisions (e.g., D62/D63), Immediate Next Steps, and Links to Active Results (`docs/research/results/p5_medikids_*`).
   - When a phase closes, move its one-line summary to `DECISIONS.md` and overwrite `PROJECT_STATE.md`.
4. **`DECISIONS.md` (~9 KB, ~120–180 lines)** — *Replaces inline D1–D63 prose in `PROGRESS_PLAN.md`.*
   - One Markdown table: `| ID | Date | Status | Topic | Ruling (1–2 sentences) | Source Doc |`.
   - Agents scan the table in ~2.2k tokens and open the specific `docs/research/...` file only when working on that mechanism.
5. **`choice_model/README.md` (~4 KB, <120 lines)** — *Replaces the 169 KB append-only lab notebook.*
   - Module map (`00_params.R` through `23_age_coverage.R`), `cm_params()` presets (`s14`, `p2`), CLI usage for `run_projection.R` and `score_policy()`, and pointer to `docs/archive/logs/choice_model_lab_notebook_s1_p3.md`.

### 3.3 Estimated Token Savings

| Workflow | Current Files Loaded | Current Size | Current Est. Tokens | Target Files Loaded | Target Size | Target Est. Tokens | Savings |
|---|---|---:|---:|---|---:|---:|---:|
| **Standard AI session bootstrap** | `pick_back_up_sunday.md` + `PROGRESS_PLAN.md` + `NewPath.md` + `choice_model/README.md` + `timeline.md` | 458.8 KB | **~114,700** | `README.md` + `AGENTS.md` + `PROJECT_STATE.md` + `DECISIONS.md` + `choice_model/README.md` | ~26.5 KB | **~6,625** | **-94.2%** (~108k tokens saved/session) |
| **Minimal coding task bootstrap** | `pick_back_up_sunday.md` + `PROGRESS_PLAN.md` | 211.6 KB | **~52,900** | `AGENTS.md` + `PROJECT_STATE.md` | ~9.5 KB | **~2,375** | **-95.5%** (~50.5k tokens saved/session) |
| **Choice-model module lookup** | `choice_model/README.md` | 169.2 KB | **~42,300** | `choice_model/README.md` (rewritten) | ~4.0 KB | **~1,000** | **-97.6%** (~41.3k tokens saved) |
| **Repo file-tree scan (`git ls-files`)** | 1,982 tracked paths | ~95 KB | **~23,800** | ~400 tracked paths | ~18 KB | **~4,500** | **-81.1%** (~19.3k tokens saved) |

At typical multi-turn agent usage, cutting bootstrap context by ~108k tokens per session prevents premature context compaction, eliminates contradictory instructions from stale handoffs, and directly cuts API token cost.

---

## 4. Hidden Dependencies & Safety Guards (Verified in Code)

Before executing any move or cleanup, account for these **four verified code dependencies**:

1. **`choice_model/tests/test_params.R:125`**
   - Hardcodes `rpt <- readLines("choice_model/output/session15d_t9_report.md", warn = FALSE)`.
   - **Guard:** When moving `session15d_t9_report.md` to `docs/research/session15/`, update line 125 of `test_params.R` in the **same commit** and re-run `Rscript choice_model/tests/test_params.R`.
2. **`choice_model/tests/test_params.R:215`**
   - Hardcodes `ok(!file.exists("choice_model/analysis/t9_prelude.R") && file.exists("choice_model/analysis/archive/t9_prelude.R"), ...)`.
   - **Guard:** Do **not** move `choice_model/analysis/archive/t9_prelude.R` out of `choice_model/analysis/archive/` (keep `t9_prelude.R` directly in `archive/` or update line 215).
3. **`choice_model/ops/run_gates.sh:15`**
   - Runs `git archive aa74f84 choice_model/R | tar -x -C "$SCR/ref0"`.
   - **Guard:** Never rename `choice_model/R/` and never rewrite git history in a way that invalidates commit `aa74f84` without updating `run_gates.sh`.
4. **`choice_model/tests/check_projection_identity.R:30` and `test_homogeneity.R:22`**
   - Require `references/code_releases/github/premium-growth-model/prepped_data/mad/b251028i/macro_forecast.csv`.
   - **Guard:** Keep `references/code_releases/github/` intact locally and document its clone recipe in `README.md` / `AGENTS.md`.
5. **68 scripts in `choice_model/analysis/`**
   - Hardcode `choice_model/output/...` as their read/write directory.
   - **Guard:** Keep `choice_model/output/` as the runtime output directory (just gitignored!) rather than renaming it. Archived analysis scripts continue to work if ever re-run from repo root.

---

## 5. Safe Staged Migration Checklist

Execute in **5 small, independently verifiable commits** on a dedicated branch (`git switch -c repo-cleanup`), running fast verification after each stage and `run_gates.sh` before merging to `main`. Every `git mv` preserves full rename history; `git rm --cached` removes files from git tracking **without deleting local copies**.

### Stage 0: Pre-Flight Safety Backup & Branch

```bash
cd /Users/mtkonczal/Documents/command_line_AI_projects/cracking_HISIM2
git status --short                                # Confirm no unintended edits
git tag pre-cleanup-2026-12-01                    # Lightweight recovery anchor
git switch -c repo-cleanup
```

### Stage 1: Stop the Bleeding — Update `.gitignore` & Untrack Regenerable Outputs (Zero File Loss)

1. Append the following rules to `.gitignore`:
   ```gitignore
   # --- Choice-model runtime outputs (regenerable; curated tables live in results/) ---
   choice_model/output/**/*.rds
   choice_model/output/**/*.log
   choice_model/output/**/*.progress
   choice_model/output/**/*.time
   choice_model/output/**/*.done
   choice_model/output/**/DONE
   choice_model/output/logs/

   # --- Base-file ephemeral check & seed-noise outputs ---
   base_file/output/chk/
   base_file/output/s50*/
   base_file/output/logs/
   base_file/output/wealth_impute.log

   # --- Scratch logs & completion markers ---
   scratch/*.log
   scratch/*_done
   scratch/anch_last.csv

   # --- Regenerable rendered Quarto report (rebuild via quarto render) ---
   pgm_r/pgm_replication_report.html
   ```
2. Untrack (keeping local files intact) the giant `.rds` binaries, logs, markers, `base_file/output/chk/`, and `pgm_replication_report.html` (use `--ignore-unmatch` so already-ignored `.rds` files in `choice_model/output/` do not abort `git rm`):
   ```bash
   git rm --cached --ignore-unmatch -r choice_model/output/logs
   git rm --cached --ignore-unmatch 'choice_model/output/*.rds' 'choice_model/output/*/*.rds'
   git rm --cached --ignore-unmatch 'choice_model/output/*.log' 'choice_model/output/*.progress' \
                   'choice_model/output/*.time' 'choice_model/output/*.done' \
                   'choice_model/output/*/DONE' 'choice_model/output/*.txt' \
                   'choice_model/output/*.sh'
   git rm --cached --ignore-unmatch -r base_file/output/chk base_file/output/logs base_file/output/wealth_impute.log
   git rm --cached --ignore-unmatch pgm_r/pgm_replication_report.html
   git commit -m "chore(cleanup): tighten .gitignore and untrack regenerable RDS/logs/HTML outputs"
   ```
3. *(Optional, same stage)* Copy headline MediKids Stage 1/2/v5a summary tables (`tables.md` + headline CSVs) into `results/medikids_2026-11/` and then untrack the remaining 733 raw CSVs in `choice_model/output/` (`git rm --cached --ignore-unmatch 'choice_model/output/*.csv' 'choice_model/output/*/*.csv'`) after adding `choice_model/output/**/*.csv` to `.gitignore`.

### Stage 2: Declutter Root & Archive Historical Docs, HTMLs, and MEPS Side Project

```bash
mkdir -p docs/archive/handoffs docs/archive/logs docs/research/{preregistrations,designs,decisions,results,session15}
mkdir -p reports/archive side_projects/meps_explainer

# 1. Move canonical narrative & plan docs into docs/
git mv NewPath.md PROJECT_STORY.md docs/

# 2. Archive superseded root handoffs & manuals
git mv pick_back_up_sunday.md second_next_steps.md session15_agent_rules.md \
       investigate_gap.md DeepSeek_second_round.md docs/archive/handoffs/

# 3. Archive historical root HTML checkpoints & memos
git mv checkpoint_2026-11-25.html checkpoint_2026-11-26.html waiting-on-you.html \
       hisim2_assessment_memo.html hisim2_overview.html othermodelestimates.html \
       panel_of_AI_signoff.html deepseekthoughts.html reports/archive/

# 4. Track current active HTML briefs in reports/ (or keep index.html at root if serving via launch.json)
mv medikids_memo.html reports/medikids_memo.html
mv index.html reports/index.html   # Update .claude/launch.json or leave index.html at root
git add reports/medikids_memo.html reports/index.html

# 5. Isolate MEPS side project
git mv MEPS_explainer.html side_projects/meps_explainer/
git mv scratch/meps_explainer/* side_projects/meps_explainer/

# 6. Move tracked markdown research memos out of choice_model/output/
git mv choice_model/output/session15*_report.md docs/research/session15/
git mv choice_model/output/*_prereg*.md docs/research/preregistrations/
git mv choice_model/output/*_design*.md choice_model/output/*_scoping.md docs/research/designs/
git mv choice_model/output/*_decisions.md choice_model/output/*_consensus*.md docs/research/decisions/
git mv choice_model/output/*.md docs/research/results/
```

**Required code fix in Stage 2 (before committing):**
- Edit `choice_model/tests/test_params.R` line 125: change `"choice_model/output/session15d_t9_report.md"` to `"docs/research/session15/session15d_t9_report.md"`.
- Verify immediately:
  ```bash
  OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/tests/test_params.R
  ```
- Commit Stage 2.

### Stage 3: Archive Historical Analysis Scripts & Clean `scratch/`

```bash
mkdir -p choice_model/analysis/archive/{session15,phase2_4,scratch_diagnostics}

# Keep active Phase 5 runners + p4_t2b_anchors.R in choice_model/analysis/; archive prior phases
git mv choice_model/analysis/t2_*.R choice_model/analysis/t3_*.R \
       choice_model/analysis/t4_*.R choice_model/analysis/t5_* \
       choice_model/analysis/t6_*.R choice_model/analysis/t7* \
       choice_model/analysis/t8* choice_model/analysis/archive/session15/

git mv choice_model/analysis/p2_*.R choice_model/analysis/p3_*.R \
       choice_model/analysis/p4_offer_*.R choice_model/analysis/p4_t1_*.R \
       choice_model/analysis/p4_t2a_*.R choice_model/analysis/p4_t2b_diag.R \
       choice_model/analysis/p4_t2c_*.R choice_model/analysis/p4_t2d_*.R \
       choice_model/analysis/p4_t3*.R choice_model/analysis/scratch_p4_t3d_convdiag.R \
       choice_model/analysis/archive/phase2_4/

# Archive tracked diagnostic scripts from scratch/ (restricted to tracked files so untracked
# run_anchors_pair.sh and run_v5a_gates.sh do not abort git mv; leaves scratch/ purely ephemeral)
git ls-files -z 'scratch/*.R' 'scratch/*.sh' scratch/neon_brief_medikids_2026-11-30.md \
  | xargs -0 -I{} git mv {} choice_model/analysis/archive/scratch_diagnostics/

# Remove untracked ephemeral logs, markers, and ad-hoc wrappers in scratch/ (local disk only)
rm -f scratch/*.log scratch/*_done scratch/anch_last.csv scratch/anch_v*.csv \
      scratch/pdf_cites_for_review.txt scratch/run_anchors_pair.sh scratch/run_v5a_gates.sh
```
- Note: Leave `choice_model/analysis/archive/t9_prelude.R` directly in `choice_model/analysis/archive/` so `test_params.R:215` continues passing untouched.
- Commit Stage 3.

### Stage 4: Author the Lean Entry-Point Docs & Archive the Monoliths

1. Archive the three monoliths verbatim via `git mv`:
   ```bash
   git mv PROGRESS_PLAN.md docs/archive/logs/PROGRESS_PLAN_v1_2026-12-01.md
   git mv timeline.md docs/archive/logs/timeline_s1_p5.md
   git mv choice_model/README.md docs/archive/logs/choice_model_lab_notebook_s1_p3.md
   ```
2. Author the five lean, size-capped files:
   - `README.md` (~4 KB)
   - `AGENTS.md` (~4.5 KB) + `ln -s AGENTS.md CLAUDE.md`
   - `PROJECT_STATE.md` (~5 KB, strictly <150 lines)
   - `DECISIONS.md` (~9 KB, table of D1–D63+)
   - `choice_model/README.md` (~4 KB)
3. Commit Stage 4.

### Stage 5: Local Disk Hygiene, Full Gate Verification & Optional Git History Slimming

1. **Reclaim ~760 MB of local disk safely** (gitignored files only):
   ```bash
   # Exact duplicates of choice_model/output/*.rds with zero code references (59 MB)
   rm -rf data/processed/analysis_cache

   # Delete OS cruft
   find . -name '.DS_Store' -not -path './.git/*' -delete

   # OPTIONAL (only after D63 noise benchmark is finalized): reclaim ~700 MB
   # rm -f data/processed/base_file/*_{chk,s507h,s507p,s508h,s508p,s509h,s509p}.rds
   # rm -rf base_file/output/{chk,s507h,s507p,s508h,s508p,s509h,s509p}
   ```
2. **Run full verification gates** before merging `repo-cleanup` into `main`:
   ```bash
   bash choice_model/ops/run_gates.sh
   ```
   Confirm `rc.txt` has zero nonzero exits and `ident_legacy`, `ident_new`, and `projid` report `IDENTICAL`.
3. **Optional — only before pushing to a public GitHub remote:**
   - Currently `.git/` is 142 MB because of five historical `.rds` blobs (`p5_medikids_stage2_batch_2026-11-30.rds` at 81.2 MB is close to GitHub's 100 MB single-file hard limit).
   - **Do NOT run `git filter-repo` during active development** because rewriting SHAs would invalidate `PREREG_COMMIT` hashes recorded in pre-registration docs and `aa74f84` in `run_gates.sh`.
   - Instead, keep full history intact on this local repo; if publishing a clean public release later, either push as-is (all blobs are <100 MB) or create a clean release tag/mirror with `git filter-repo --strip-blobs-bigger-than 5M` on a **separate** public-export clone.

---

## Wave 1 Execution Log (2026-12-01)

Executed Stages 1–3 on the working tree without committing (`git commit` deferred for final review). All local `.rds` files in `choice_model/output/` and `data/processed/base_file/` were preserved untouched on disk; `choice_model/R/`, `choice_model/run_families.R`, and `references/` (including Neale Mahoney's HTML + `_files/`) were not touched.

### Exact Actions Completed

1. **Stage 1 (Git hygiene & `.gitignore`):**
   - Updated `.gitignore` to ignore `choice_model/output/**/*.{rds,csv,log,txt,progress,time,done,sh,md,png}`, `choice_model/output/**/DONE`, `choice_model/output/logs/`, `base_file/output/{chk,s50*,logs,wealth_impute.log}`, `scratch/{*.log,*_done,anch_last.csv}`, and `pgm_r/pgm_replication_report.html`.
   - Verified zero references to `analysis_cache` across all R/shell code (`grep` returned zero matches) and deleted the 59 MB duplicate directory `data/processed/analysis_cache/`.
   - Copied curated MediKids Stage 1 and Stage 1 `v5a` summary tables (`tables.md` + CSVs) into `results/medikids_2026-11/{stage1,stage1_v5a}/`.
   - Untracked generated outputs via `git rm --cached --ignore-unmatch` (preserving all local files on disk). Tracked files in `choice_model/output/` dropped from **1,354 to 0**; total git-tracked files dropped from **1,982 to 687** (-65.3%).
2. **Stage 2 (Archive historical docs, HTMLs, memos & scripts):**
   - Moved `NewPath.md` and `PROJECT_STORY.md` to `docs/`; archived 5 superseded root handoffs (`pick_back_up_sunday.md`, `second_next_steps.md`, `session15_agent_rules.md`, `investigate_gap.md`, `DeepSeek_second_round.md`) to `docs/archive/handoffs/`; archived the 3 monoliths (`PROGRESS_PLAN.md`, `timeline.md`, `choice_model/README.md`) to `docs/archive/logs/`.
   - Moved 8 historical root HTML checkpoints/memos to `reports/archive/` (kept active linked `index.html` and `medikids_memo.html` at root so `.claude/launch.json` and `href="medikids_memo.html"` stay valid).
   - Isolated the MEPS side project (`MEPS_explainer.html` + `scratch/meps_explainer/*`) into `side_projects/meps_explainer/`.
   - Moved tracked research `.md` memos out of `choice_model/output/` into `docs/research/{session15,preregistrations,designs,decisions,results}/`.
   - Updated `choice_model/tests/test_params.R:125` to read `docs/research/session15/session15d_t9_report.md`.
   - Archived Session 15 (`t2_*`–`t8*`) and Phase 2–4 (`p2_*`–`p4_*` except active `p4_t2b_anchors.R`) scripts into `choice_model/analysis/archive/{session15,phase2_4}/`, keeping `t9_prelude.R` directly in `choice_model/analysis/archive/` (`test_params.R:215`).
   - Archived tracked `scratch/` diagnostic scripts into `choice_model/analysis/archive/scratch_diagnostics/` and removed untracked ephemeral `.log`/`*_done`/ad-hoc wrapper files from `scratch/`.
3. **Stage 3 (Lean AI bootstrap stack):**
   - Created `README.md` (4,437 B, 53 lines), `AGENTS.md` (4,561 B, 50 lines) + `CLAUDE.md -> AGENTS.md` symlink, `PROJECT_STATE.md` (4,556 B, 45 lines), `DECISIONS.md` (7,813 B, 41 lines), and slim `choice_model/README.md` (4,089 B, 54 lines).

### Measured Token & File Reductions

| Metric | Before | After | Change |
|---|---:|---:|---:|
| Standard AI bootstrap (`README` + `AGENTS` + `PROJECT_STATE` + `DECISIONS` + `choice_model/README` vs prior 5 handoff/monolith files) | 458,800 B (~114,700 tok) | **25,456 B (~6,364 tok)** | **-94.5%** (~108.3k tok saved/session) |
| Minimal coding bootstrap (`AGENTS` + `PROJECT_STATE` vs `pick_back_up_sunday` + `PROGRESS_PLAN`) | 211,557 B (~52,889 tok) | **9,117 B (~2,279 tok)** | **-95.7%** (~50.6k tok saved/session) |
| `choice_model/README.md` | 169,205 B (~42,301 tok) | **4,089 B (~1,022 tok)** | **-97.6%** |
| Total git-tracked files (`git ls-files`) | 1,982 | **687** | **-65.3%** (-1,295 files) |
| Tracked files in `choice_model/output/` | 1,354 | **0** | **-100%** |
| Local disk reclaimed (verified unused duplicate `analysis_cache/`) | 59 MB | **0 MB** | **-59 MB** |

### Verification

- Ran `OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/tests/test_params.R`: **All params tests passed** (including `session15d_t9_report.md` parsing at `test_params.R:125` and `t9_prelude.R` archive assertion at `test_params.R:215`).
