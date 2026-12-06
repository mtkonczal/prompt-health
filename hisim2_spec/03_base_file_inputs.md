# What the HISIM2 base file needs

The person-level inputs the household choice and employer modules read, where CBO gets each one, and where we would get it. The row-by-row crosswalk is in `03_base_file_inputs.csv`.

## Recommendation: build the base file from Census public-use ASEC files

CBO's HISIM2 code uses Census Bureau variable names (`h_seq`, `old_h_seq`). CBO's public `CPS-tax-filing-units` repo reads the Census public-use ASEC files directly: `hhpub`, `pppub`, and variables like `a_age`, `a_famrel`, `wsal_val`. So CBO's base file is very likely built from Census's files, not IPUMS. Building ours the same way has three advantages:

- We can translate and run CBO's tax-unit code against the same input it was written for.
- Coverage variables can be taken exactly as Census releases them for a given year, including the post-2019 redesign items.
- The files are public with no account, and one survey year is one download.

IPUMS stays the right source for long harmonized series, such as the 1988-2026 age/sex index we already rebuilt.

## What comes from the CPS and what is imputed

**From the CPS directly:**
- household and family structure;
- age, sex, marital status;
- state;
- income components;
- employment, hours, firm size (before CBO re-imputes it), industry;
- citizenship, nativity, year of entry;
- disability and self-reported health;
- base-year coverage by source.

**Imputed or modeled by CBO** (each needs its own build step):

| Input | CBO's method | Our likely route |
|---|---|---|
| Tax units, taxes, AGI, MAGI, marginal tax rates | CBO tax-unit model; NBER TAXSIM | Translate `CPS-tax-filing-units` to R; PolicyEngine-US or TAXSIM for taxes |
| Self-employment and capital gains | Re-imputed from IRS SOI | Simplify first; revisit if subsidies or MAGI are sensitive |
| Legal status | Borjas method (2019); `legal-status-model` now | Run CBO's `legal-status-model` (Stata, so translate); needs OHSS totals |
| ESI offers and eligibility | Regressions on MEPS-HC | MEPS-HC public files |
| Firm size and synthetic firms | MEPS-IC plus confidential IRS data | MEPS-IC tables, Census SUSB; see `02_employer_offers.md` |
| Health spending distributions (16 or 14 states) | MEPS-HC with 12 months of private coverage, aligned to NHEA (Bernard, Selden and Pylypchuk 2015) | MEPS-HC public files; method in the 2019 data paper |
| Wealth (2021 specification only) | Not documented | SCF or SIPP |
| Medicaid/CHIP and Medicare eligibility | Unreleased rules macros | Our own rules by state and year, or PolicyEngine-US |
| Plan premiums and cost sharing | RWJF HIX Compare, CMS, MEPS-IC, KFF | Public files |
| Reweighting to projections | Optimization to CBO demographic targets | Later; base year first |

## Choices to settle before pulling data

1. **Base year.** CBO used 2015 (2019 paper) and 2017 (2021 deck). For us, the latest ASEC with stable coverage questions makes most sense, checked against the coverage targets in `targets/`.
2. **Coverage timing.** CBO uses coverage at a point in time (at interview), not "any time last year." That means using the ASEC's current-coverage (`NOW_*`) items.
3. **Which utility specification to target first.** The 2019 form matches the released code and can be tested against it. The 2021 form is what CBO uses now. See `01_household_choice.md`, Section 9.

Variable names marked `low` or `verify` in the CSV should be checked against the codebook for the chosen ASEC year before writing the read script. Census renamed many health insurance items in the 2019 redesign.
