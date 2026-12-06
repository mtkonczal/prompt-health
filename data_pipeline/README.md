# Data pipeline

Scripts that pull raw source data, so our replication does not depend on CBO's processed summaries.

## Layout

```
data_pipeline/ipums_cps/   scripts that request IPUMS CPS extracts
data/raw/ipums_cps/        downloaded extracts, one dated folder per pull (never overwritten)
data/processed/cps/        outputs built from raw data
```

## IPUMS CPS ASEC

Requires `IPUMS_API_KEY` in `~/.Renviron`. Scripts read it with `Sys.getenv()` and never print it.

| Script | What it pulls | Used by |
|---|---|---|
| `ipums_cps/01_request_pgm_extract.R` | ASEC 1988-2026: age, sex, private coverage (HCOVPRIV, PHINSUR), weights (HINSWT, ASECWT), plus identifiers | `pgm_r/run_cps_index.R`, which rebuilds CBO's age/sex cost index |

Each pull writes `extract_definition.json` (the exact request, re-submittable with `ipumsr::define_extract_from_json()`) and `extract_info.txt` (IPUMS extract number and timestamps) next to the data.

```bash
Rscript data_pipeline/ipums_cps/01_request_pgm_extract.R
```

```bash
Rscript pgm_r/run_cps_index.R
```

## Next extracts for HISIM2

HISIM2's base file is the full CPS ASEC person record, so later extracts will add households, families, income components, employment, firm size, and health insurance detail. Keep each as its own numbered request script with a narrow variable list.
