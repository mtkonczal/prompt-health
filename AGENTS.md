# PROMPT Working Rules

## Goal

Maintain a clean, reproducible health-insurance microsimulation prototype (`choice_model/`) to:
1. Run the locked **PROMPT** calibration (`choice_model/config/v02_literature.R`, literature elasticities, v0.2.1: β = 58.50, θ = 0, BDS-based temporary-offer multiplier; no CBO-fitted parameters). The 2026-anchored Calibration A (`choice_model/config/v02_anchored_2026.R`, β = 25.01, θ = 0.025) is retired as of v0.2.1 and kept only for reference.
2. Compare model outputs against real-world data (2025–2026 expiration, silver loading, 2027 prospective targets) and outside models (CBO, Urban, RAND) across policy scenarios and timings.
3. Explain, in both text and graphics, where the prototype aligns and misses.

## Scientific & Engineering Rules

1. **Never refit behavioral parameters to held-out targets or outside scores.** Keep the locked PROMPT parameters fixed when comparing against CBO, Urban, RAND, or prospective data. Report misses plainly alongside hits.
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
