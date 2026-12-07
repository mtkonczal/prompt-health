# Claude Handoff: Next Steps for `PROMPT` (Prompt-coded Reform Outlay Microsimulation & Policy Testbed)

**Written:** 2026-12-06 (after Step 2)
**Branch / HEAD:** `main` at `c59f2c5` (Step 2 committed; pre-registration `bc5189f`)
**Bootstrap reading order:** `AGENTS.md`, `PROJECT_STATE.md`, `DECISIONS.md` (especially `D66`-`D69`), `choice_model/README.md`, `docs/research/results/step2_v5_p4_d34_results.md`, and this file.

**Owner decision (2026-12-06):** before Step 3, decompose why the `P5` OEP trim moves the D34 scorecard so much (section 3). Do not start Step 3 until that memo is written.

---

## 1. Non-Negotiable Ground Rules (Read Before Running Anything)

1. **Single R process at a time, thread-pinned:** prefix every R run with `OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1` (and `data.table::setDTthreads(1L)` inside scripts). The 16 GB machine swaps with concurrent R model processes. Subagents must never run R.
2. **Default-OFF switches + bit-identical OFF path:** every empirical change goes behind a default-OFF `cm_params()` or base-file switch. Add any new `cm_params()` field to `new_fields` in `choice_model/tests/test_params.R`. `asec2026_persons_v4.rds` stays `cm_base_file()`'s default.
3. **Protected paths (do NOT touch):**
   - `base_file/R/06_taxes_eligibility.R` (MD5 keys the 35-minute PolicyEngine-US cache).
   - `choice_model/tests/reference/` and `choice_model/tests/fixtures/`.
   - Never run R inside `references/code_releases/github/*`.
4. **Owner's uncommitted edits: never stage or touch.** `healthcare_model_slides.{html,pdf,qmd}`, plus the PROMPT branding rename in `DECISIONS.md` (D67 row), `PROJECT_STATE.md` (title line), `README.md`, `choice_model/README.md`, `hisim2_public_memo.html`, `index.html`, `medikids_memo.html`. When you must commit `DECISIONS.md` or `PROJECT_STATE.md`, stage only your own lines. Step 2 did this by building the index blob from `git show HEAD:<file>` plus its own edits, then running `git update-index --cacheinfo`.
5. **Pre-registration (`D28`):** commit a `*_prereg.md` in `docs/research/preregistrations/` BEFORE solving any new grid. State mechanisms, not just directions. Fix mistakes later in dated addenda; never rewrite.
6. **Hygiene:** never commit `.rds` or `choice_model/output/*`. Always `git add <explicit paths>`, never `-A` or `.`.
7. **Writing:** no em dashes in human-facing prose. Report misses and surprises side by side.

### Gate locale (new, important)
`run_gates.sh` identity steps hash `serialize()` output. Format 3 embeds the native encoding, and the fixtures were written under UTF-8. In a C-locale shell, `ident_legacy` and `ident_new` report `DIFFERENT` with `|dR| = 0` even when the code is bit-identical. **Run the gates with `LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8`:**

```bash
LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8 bash choice_model/ops/run_gates.sh <scratch_dir>
```

Making the script locale-proof (export UTF-8 inside it, or hash values instead of serialized objects) is an owner decision, because it may mean re-writing protected fixtures.

### Peer advisor (owner preference)
At session start, spawn a standing Opus agent as a read-only peer: no R, no edits, no commits. Consult it whenever something unexpected happens (gate failures, pre-registration misses, surprising magnitudes) and when interpreting results. Ask for its interpretation, the cheapest discriminating checks ranked, and agree / partly / disagree. Aim for consensus, and record disagreements in the results memo. In Step 2 it found the locale cause and two mechanism errors in the lead's reading.

---

## 2. Where Step 2 Left Things (`D69`, `c59f2c5`)

- **Built (non-default):** base file `v5` (`D39a` `stage2_ss_area = FALSE`, `D39b` `cbo_ihs_insured = TRUE`, `hiu` dual draw, `P5` `oep_100_150_target = 0.30`), `v5_notrim` (same without the trim), the `v5` wealth file, and extra dual seeds `_s507`-`_s509`. All `.rds` files are in `data/processed/base_file/` (gitignored), built by `base_file/build_v5.R`. The `p4` preset is `cm_params("p4")`. 2025-26 income uprating is still deferred (protected file).
- **Fix:** `fm_pool_zero_cells()` in `choice_model/R/09_family_calibrate.R` merges a zero-target family member cell into its FPL-band cell. It is a no-op on `v4`. Test: `test_fam_cell_pool.R`.
- **D34 scorecard, permanent ePTC** (`results/step2_v5_p4_2026-12/step2_d34_scorecard.csv`):

| Arm | <400% | 400%+ | Offers lost | dESI | dPTC | Per 400%+ entrant |
|---|---:|---:|---:|---:|---:|---:|
| `A2_v4_p4` | 3.78 | 2.62 | 2.68 | -3.51 | $48.60B | $6,467 |
| `A3_v5notrim_p4` | 3.63 | 2.57 | 2.73 | -3.65 | $46.50B | $6,347 |
| `A4_v5_p4` | 4.34 | 3.29 | 4.00 | -5.01 | $54.69B | $5,766 |
| CBO 60437 | ~3.4 | ~3.5 | | | $34B-$38B | |

- **`2021` log utility (offers off):** dPTC falls to `$34.3B` on `v5`, but only because entry falls (`4.27M` total). Credit per 400%+ entrant rises `+28%`. It does not fix the overshoot.
- **10-year `p4` projection on `v5`:** fast path every year; nominal dPTC rises `1.39x` by 2036.
- **Step 5 drafts:** `docs/research/designs/p5_governance_{statute_checklist,code_review_checklist,reviewer_briefing}.md`. Nothing in them has been verified against primary sources. They flag 10 possible statutory discrepancies; `test_core.R` and `test_ledger.R` are not in `run_gates.sh`.

---

## 3. Immediate Next Task: Decompose the OEP-Trim Effect (`A3` -> `A4`)

### What is already verified in code
- The trim changes **no person weights and no ESI coverage**: ESI is `161.91M` in both files.
- It changes CMS marketplace income targets in `cms_marketplace_targets()` (`base_file/R/11_marketplace_adjust.R:117-127`). The 100-150% bands are scaled by `alpha = 0.4965`, then shares are **renormalized**, so every other band, 400%+ included, rises about `1.30x`.
- Those targets drive the Step B quantile map that sets each enrollee's `fpl_proj_mkt`. Under `cells_on_proj_income = TRUE` (`choice_model/R/00_params.R:226`), projected income sets the calibration cell (`03_singles_data.R:172`, `07_family_data.R:122`). Enrollees move into the 150-400% and 400%+ cells, where ESI holders sit by annual income.
- Calibrated marketplace shifters enter the no-offer utility in the employer module. Holder welfare gain `dW` is pooled into `dWbar` by coworker cell (`choice_model/R/11_employer_offers.R:228`). The drop probability is `P1 = plogis(qlogis(P0) + kappa * dWbar)` (`:230`) with `d = 1 - P1/P0`.

### Candidate channels (sizes unknown)
1. **Shifter channel:** higher calibrated MKT shifters in 150-400%+ cells mean a larger `dWbar` under ePTCs, so more offer drops. This is the lead and advisor consensus for the main driver.
2. **Stayer windfall:** ePTC dollar gain per enrollee rises with FPL up to about 300%, so moving enrollees up the income scale raises infra-marginal dPTC. The advisor's rough guess is `$1.5B-$2.5B` of the `$8.2B`; not computed.
3. **Mixed households:** an HIU's `fpl_proj` comes from any marketplace member (`07_family_data.R:93`), so ESI holders living with marketplace enrollees get a different no-offer credit.
4. **CSR load / `R0`** (`0.315 -> 0.284`, `1.044 -> 1.027`): predicts the opposite sign; probably second order.

### Steps
1. **Pre-register first** (`docs/research/preregistrations/step2b_oep_trim_decomp_prereg.md`, committed before any run). Give a mechanism and a predicted share of the `A3 -> A4` gap (offers lost `+1.27M`, 400%+ entrants `+0.73M`, dPTC `+$8.19B`) for each channel.
2. **Read existing objects (no new solves):** calibrated MKT shifters by cell (singles `S$cal`, families `F$cal$delta`) for `v5_notrim + p4` vs `v5 + p4`; holder `dWbar` and offers lost by FPL band and coworker cell; and a count of mixed-household holders (holder HIUs with non-NA `fpl_proj_mkt`) with their `fpl_proj` change between files.
3. **Runs (one R process, about 2.5 min per arm, CY2026 permanent ePTC, `p4`):**
   - `D1/D2`: `A3` and `A4` with `offer_kappa = 0` (pass via `cm_params("p4", offer_kappa = 0)`; check that `offer_kappa_temp` is irrelevant to the perm arm). Isolates the offer channel. What remains is the stayer windfall plus direct entry.
   - `D3/D4`: `A3` and `A4` with `cells_on_proj_income = FALSE`. Isolates cell reassignment.
   - `D5`: hybrid base file, `v5` with `v5_notrim`'s `fpl_proj_mkt` (and `mkt_sub_adj`, if it differs) swapped in by `pid`. Splits Step B (projected-income map) from Step A (relabeling). Build it in a scratch script; do not edit `build_v5.R`.
   - `D6` (needs a new default-OFF option, pre-registered): a trim variant that sends the removed 100-150% mass only to 150-250% FPL, not proportionally to every band. Add a base-file argument such as `oep_trim_realloc = c("proportional", "150_250")` in `cms_marketplace_targets()`, defaulting to `"proportional"` so `v5` is unchanged. Build `v5_trim150250` and score it as `A4'`.
4. **Write `docs/research/results/step2b_oep_trim_decomp_results.md`:** a channel table against the pre-registered shares, hits and misses, and a verdict on whether `v5`'s 400%+ count gain is real or an artifact of the reallocation rule. Include the advisor's view.
5. **Ruling (`D70`):** which trim (none, proportional, or 150-250) should Step 3 and Step 4 use, or should they run on both `v4` and `v5`? Update `PROJECT_STATE.md`, run the gates under UTF-8 if any code changed, then commit with explicit paths.

**Reuse:** `choice_model/analysis/run_step2_d34_diagnostic.R` (`fpl400_decomp()`, `cov_all_esi()`) for scoring. Copy it to a new runner; do not edit a script while it runs.

---

## 4. Remaining Approved Roadmap (`D68`, After the Decomposition)

### Step 3: MediKids (S. 5037) Phase C & `2021` Log-Utility Sensitivity
1. Parent-level decomposition of the `+0.27M` Stage 1 adult (26-64) uninsured rise (`+0.83M` under `donor_cell`; `reviews/2026-12-01_neon_review/03_open_decisions_medikids.md`): real drop-off when children leave family ESI, or a tier/choice-set artifact?
2. A `DUAL` (own ESI + Medicaid) alternative for 19-25 singles in `choice_model/R/21_nondep_par.R` / `22_nondep_par_scenario.R`, behind a default-OFF switch.
3. Rerun the MediKids Phase B headline on `v4` and on the base file chosen in `D70`, with the 4-seed dual noise benchmark (`_v5`, `_v5_s507`..`_s509` exist, but they carry the proportional trim; rebuild if `D70` picks another).
4. `2021` log-utility sensitivity on MediKids (offers off). This requires lifting or bypassing the `2019`-only guard in `build_scenario_state()` (`choice_model/R/16_scenario.R`, "Scenario states: 2019 utility form only"), so scenario states rebuild the `2021` state costs `O` row-wise. Step 2 showed `2021` cuts `dUN` by about 30% on ePTC, so this matters for high-income crowd-out.
5. Pre-register and build the 10-year FY2027-2036 phase-in ledger: years 1-2 at `$0`, a voluntary ramp `55% / 85% / 100%` in years 3-5, and newborn auto-enrollment cohorts. Report federal Medicaid, PTC, on- and off-budget ESI offsets, state effects, and a provider-rate-parity sensitivity.

### Step 4: Medicare Buy-In Employer Response, Induced Utilization, 10-Year Path
Pre-registered. Wire `eo_scenario()` / `p4` offer response and an induced-utilization sensitivity into `choice_model/R/26_medicare_buyin.R`, plus a FY2027-2036 path comparing the `mbi_premium` and `aca_silver` pegs.

### Step 5: Governance Package
Drafts exist (section 2). Remaining work:
- A human verifies each checklist row.
- The owner decides whether to add `test_core.R`, `test_ledger.R`, `test_generosity*.R`, `test_transition.R` and `test_p5_mbk_ecd*.R` to `run_gates.sh`.
- Fix the stale comments the code-review draft lists (`18_ledger.R:33`, `18_esi_contrib.R:166` say the OASDI cap is unmodeled; `00_params.R:454` `pov_scale` year; `24_public_option_rf.R:136`).
- Re-check the draft line numbers against `c59f2c5`.
