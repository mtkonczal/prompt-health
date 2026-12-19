# PROMPT Working Rules

## Goal

Maintain a clean, reproducible health-insurance microsimulation prototype (`choice_model/`) to:
1. Run the locked **PROMPT Core v0.3** calibration (`choice_model/config/v03_literature.R`, tag `v0.3.0`, SHA-256 `8fac98ce58eb3bdf2059d10aad2f093ba232b5040c31c892c655ed2441bf33d8`; `v02_literature.R` preserved for regression fixtures). Literature elasticities enter as inputs, matched by construction, and shocks are stated in real 2026 dollars. The logit scale β(age, fpl) multiplies a continuous piecewise-linear curve through seven knots by `(clamp(fpl_proj_base, 138, 400) / 214.2)^η` with `η = 0.8767`, fit jointly to Tebaldi (2025) Table 3 row 3, CommCare, and Tebaldi Online Appendix Tables S2/S3 (`docs/prereg_v03.md`). MKT/OFF nesting uses Saltzman (2019) `μ = 0.35`. Employer offer slopes `κ` match AFG (2014) under policy-path holder mechanics (`holders_drop`), with `offer_public_freeze = TRUE` (Rung 3b `FALSE` shown side-by-side). Sourced constants replace hand-set defaults: MEPS-HC 2023-24 `mcd_oop_share = 0.0291`, KFF EHBS 2026 ESI plan/growth, W12 cell cuts on `MKT`/`ESI` only, closed `mbi_ledger()`, and PO Anderson solver. θ = 0. The temporary-offer multiplier is BDS-based. No parameters are fit to CBO. Removed so far: legacy v0.1 presets and Calibration A (v0.2.2), and the CBO-fitted transition λ (v0.2.5, now NA).
2. Compare model outputs against real-world data (2025–2026 expiration, silver loading, 2027 prospective targets) and outside models (CBO, Urban, RAND) across policy scenarios and timings.
3. Explain, in both text and graphics, where the prototype aligns and misses.

## Scientific & Engineering Rules

1. **Never refit behavioral parameters to held-out targets or outside scores.** Keep the locked PROMPT parameters fixed when comparing against CBO, Urban, RAND, or prospective data. Report misses plainly alongside hits.
1a. **Literature inputs are matched in their own estimand and units.** Reproduce a study's sample, shock and outcome definition. State its dollar shocks in model-year dollars: CPI-U from the study period to 2026 (v0.2.5 found nominal shocks had roughly doubled β). Do not weaken a literature target to fit an inherited structure; change the structure.
2. **Verify accounting and conservation.** Enrollment must sum to the population universe, federal ledger identities must close, and premium loops must converge cleanly.
3. **Truthfulness & empirical integrity.** Never claim a run or test that did not execute. Flag any change to sample definition, weighting, deflators, units, or empirical meaning.
4. **Writing style.** Keep prose concise and direct. No em dashes; use they/them for generic people.

## Compute & Operational Notes

- **Thread-pinned R:** Prefix R commands with `OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1` (and `data.table::setDTthreads(1)` in scripts). On 16 GB RAM, run at most 1–2 R model processes at a time.
- **Never edit a running R script.**
- **Do not touch `base_file/R/06_taxes_eligibility.R`:** The PolicyEngine cache key includes its MD5; even a comment edit triggers a ~35-minute PolicyEngine rerun.
- **Do not run R inside `references/code_releases/github/`** (PGM's `.Rprofile` bootstraps `renv` into the clone).
- **Known traps:**
  - `data.table::set()` mutates aliased copies in place; use `copy()`.
  - `score_policy()` mutates `p` in place when `base_cal$p_file` is set; re-read for a second base-state use.
  - Tax-unit key is composite: always join on `(PH_SEQ, taxunit_ID)`.
  - CPS ASEC weight is `MARSUPWT / 100`; tax-unit `fmwt` is already in millions.
- **File hygiene:** Never commit `.rds`, `.log`, or raw run files in `choice_model/output/` (gitignored). Put curated tables in `results/`.

## Tests

```bash
# Fast unit & accounting suite (<30s): run on code edits
bash choice_model/ops/run_fast_tests.sh

# Slow end-to-end policy & fixture checks: run on demand
bash choice_model/ops/run_slow_tests.sh
```
