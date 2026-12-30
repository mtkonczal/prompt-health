# PROMPT 0.5 Stage 1: Feasibility table, historical inputs, and decision rules

**Approved protocol frozen prior to Stage 2A, December 30, 2026.** Reference code: commit `15ba1d8f1cb3af2820b9e362a46ef29a3122ef1a` (v0.4.4, `data-v2`). Plan branch: `59e6cb6040911635e4d1662456e8f7280a6bf8aa`. No official test, calibration, policy scenario, or clean rebuild was run in Stage 1. All figures below come from read-only inspection of code, staged files, raw public files, and archived v0.4.4 outputs.

Companion deliverables: [v05_stage1_four_model_sources.md](v05_stage1_four_model_sources.md) (primary sources for PROMPT, CBO HISIM2, Urban HIPSM, and RAND COMPARE) and [v05_stage1_test_records.md](v05_stage1_test_records.md) (proposed dated test records for freeze prior to Stage 2A).

---

## 1. Master feasibility table

Feasibility reflects data access, measurement comparability, and design before seeing new scenario output. Prior exposure is recorded separately. Omitted roadmap episodes are included per [v05_plan.md](v05_plan.md).

| ID | Episode or check | 0.5 role | Feasibility | Prior exposure | Calibration overlap | Local inputs | Main gap or data flag |
|---|---|---|---|---|---|---|---|
| `T1A` | 2026 ePTC expiration (endogenous premiums, 2025 base, fixed offers) | Official replication + income diagnostics | Feasible now | Previously seen (v0.4.4 `backcasts.csv` and protocol income splits) | None for behavior; 2025 base uses 2025 CMS OEP/effectuated controls only | All local; 2025 RDS hashes match `v05_plan.md` | 2025 files outside `data-v2`; June rounded math (`-18.7%` vs `-18.0%`); income splits are selections with large `FPL_OTHR`; all-age benchmarks vs under-65 model |
| `T1B` | 2026 ePTC expiration conditional on observed 2026 price proxies (2025 base, fixed offers) | Official conditional price diagnostic | Feasible with documented price-proxy limits | Scenario not yet run; 2026 outcomes known | None for behavior; uses realized 2026 prices | Local CMS PY2025/PY2026 PUFs + KFF 51-state premiums CSV | 30 matched HC.gov states in CMS PUF (IL switched to SBM); KFF covers remaining 21 states (county plan-selection weight year unconfirmed vs PUF unweighted RA mean); `asec2025` has no rating areas |
| `T2` | Three-run bridge (2025 reversed fixed vs 2026 fixed vs 2026 full offers) | Official structural bridge (ungraded) | Feasible now | Runs 1 and 3 seen; Run 2 explored in diagnosis | Same as `T1A` (Run 1) and 2026 base (Runs 2-3) | All local | Historical evidence bears on Run 1 only; no test in 0.5 checks employer offers (`Run 3 - Run 2`) |
| `T3` | ARPA 2021-22 introduction of ePTCs | **Omitted simulation**; deliver CMS paid evidence table + gap record | Simulation infeasible in 0.5; evidence table feasible now | CMS annual/monthly totals inspected in Stage 1 | None | CMS annual (2016-2025) & monthly (2016-2026) CSVs local; missing 2021 ASEC, 2020-21 OEP PUFs, PY2021-22 Exchange PUFs, 2020-21 PE builder & spending inputs | Needs major downloads/construction; confounded by Apr 1 start, 6-mo COVID SEP, outreach, 2021 UI 133% rule, and FFCRA Medicaid freeze; CMS paid series lacks income bands |
| `T4` | Silver loading (broad-to-silver on 2026 base, fixed offers; vs Drake et al. NBER w35955) | Official transported test + receipt audit | Feasible now | Previously seen (Dec 10 error, Dec 25 post-result band) | None for behavior (2026 base already embeds silver loading) | All local (`data-v2` + `silver_loading.pdf`) | 2018-to-2026 transportability gaps; PROMPT counts credit-eligible vs study subsidized enrollees; 300-400% SE (`8.4 pp`) is low power |
| `T5` | Medicaid unwinding destinations (expansion repeal on 2026 base vs KFF 2024 survey) | Official ungraded diagnostic (`not comparable`) | Diagnostic feasible; **not comparable** for grading | Previously seen (v0.4.4 `backcasts.csv` & `core_checks.md`) | None | All local (`data-v2`) | Expansion repeal (62% `<100%` FPL, no job change) != 2023-24 procedural/income reviews; KFF lacks conditional CIs |
| `T6A` | Literature: Tebaldi (2025) Table 3 row 4 (1% all-Silver net-premium rise by age) | Official held-out diagnostic (`partially comparable`) | Feasible now | Previously seen (`-1.46%` to `-0.49%`, v0.3.5 `-1.36%` to `-0.49%`) | **Adjacent, not fitted:** shares demand model with fitted row 3 / S2-S3; `mu=0.35` from Saltzman | All local (`data-v2` + `tebaldi_2025_restud/`) | Aggregate Silver own-price switching; PROMPT misses sharply across all 7 age bins |
| `T6B` | Literature: worker ESI take-up (+10% contribution, fixed offers; Cutler 2002 et al.) | Official held-out diagnostic | Feasible now | Previously seen (`-0.0865` in v0.3) | Independent of calibration | All local (`data-v2`) | Wide multi-study band (`[-0.10, -0.03]`); needs study-level matching check in Stage 2A before grading |
| `T6C` | Literature: child Medicaid/CHIP crowd-out (+100 pp threshold; Dubay & Kenney 2009, Gruber & Simon 2008) | Official held-out diagnostic (`partially comparable`) | Feasible now | Previously seen (`0.528` in v0.3) | Independent of behavioral fit (`fam_ecd_shifter` sets base dual level only) | All local (`data-v2` + `child_income_limits_2026.csv`) | Stylized +100 pp shock above 2026 limits vs 1990s-2000s SCHIP expansions; check dual-coverage treatment in source papers |
| `T7` | Prospective 2027 forecasts (D81, frozen Dec 11, 2026) | Separate frozen track (untouched in 0.5) | Frozen; 2027 outcomes not yet released | Blind at freeze | None | Frozen CSVs in `results/forecasts_2027/` verified | Graded separately under `prospective_2027_decisions.md` (`addendum1` primary, original superseded alongside) |
| `O1` | 2023 family-glitch fix | Deferred to 0.6 | Not built for 0.5 | Previously run (`results/evidence/scorecard_v03/RESULTS.md` L93; `work_requirements_and_family_glitch.R`: `+0.23M` insured, `+0.38M` MKT, `-0.17M` ESI vs CBO) | None | Needs 2022/2023 pre-fix base & external target | Listed in `docs/roadmap.md`; outside 0.5 scope |
| `O2` | 2019 individual mandate repeal | Deferred to 0.6 | Not built for 0.5 | Not run in 0.5 | None | Missing 2018 CPS/Exchange PUF base | Confounded by 2018-19 silver loading and STLDI rule; outside 0.5 scope |
| `O3` | Staggered state Medicaid expansions | Deferred to 0.6 | Not built for 0.5 | Not run in 0.5 | None | Multi-year state bases not built | State CPS sample precision limits; outside 0.5 scope |
| `O4` | Original 2014 ACA rollout | Deferred to 0.6 | Not built for 0.5 | Not run in 0.5 | None | Missing 2013 pre-ACA base & underwriting data | Full market restructuring; outside 0.5 scope |
| `O5` | 2018 Arkansas Medicaid work requirements | Deferred / out of 0.5 scope | Insufficient CPS support | Previously run (`docs/methods.md` §14) | None | Work rules currently under review | Only 38 unweighted CPS Medicaid records in target group (`<=100%` FPL, ages 30-49) |

---

## 2. Historical inputs, software versions, and clean-checkout setup (2025 backcast)

`Rscript get_data.R small` downloads only the three 2026 `data-v2` files (`asec2026_persons_v6_areas.rds`, `asec2026_hiu_wealth_v5.rds`, `synthetic_firms_M_v6.rds`). It does not prepare the 2025 population, 2025 wealth, or 2025 CMS OEP inputs.

### 2.1 Verified software versions (local environment, December 30, 2026)

| Component | Version | Role |
|---|---|---|
| R | `4.4.2` (2024-10-31) | Population, wealth, and choice engine |
| Core & builder R packages | `data.table 1.18.4`, `Matrix 1.7.5`, `haven 2.5.5`, `readxl 1.5.0`, `readr 2.2.0`, `MASS 7.3.65`, `nnet 7.3.20`, `dplyr 1.2.1`, `purrr 1.2.2`, `tibble 3.3.1`, `tidyr 1.3.2`, `xml2 1.5.2`, `rvest 1.0.5`, `pdftools 3.9.0`, `splines 4.4.2`, `jsonlite 2.0.0` | `build_2025_v6.R`, `build_2025_wealth.R`, `get_data.R`, `backcasts.R`, reporting |
| Python (PolicyEngine venv) | `3.13.6` (`base_file/policyengine/.venv`) | `run_pe_2025.py` |
| Python packages | `policyengine-us 2.153.8`, `policyengine-core 3.37.2`, `numpy 2.5.5`, `pandas 3.1.1` | 2024 taxes & 2025 eligibility (`requirements.txt`) |

### 2.2 Complete input manifest with full SHA-256 hashes (verified December 30, 2026)

#### A. Archived 2025 processed files (pinned in `v05_plan.md`, outside `data-v2` and git)

| File | Full SHA-256 | Match vs `v05_plan.md` |
|---|---|---|
| `data/processed/base_file/asec2025_persons_v6.rds` | `a6df60a5b154f38c0cb863cda5682d08d577c8f0a789a308552eab7766d03c46` | Exact match |
| `data/processed/base_file/asec2025_hiu_wealth.rds` | `48724019489c9a8531ffcede3c2d68a4a7cf6e9f2bb41a526c3759773606b099` | Exact match |

#### B. Raw, staged, and external comparison inputs for `build_2025_v6.R`, `build_2025_wealth.R`, `backcasts.R`, `T1B`, and `T3`

Verified contents of `prompt_build_inputs.zip` (`data-v1`, SHA-256 `003f428b6833256d7eb0fc4b5d4c0d12f2292e424e93a06d67c3c0c387eb3a40`): contains CMS annual effectuated CSV, DHS OHSS legal-status files, BLS CPI-U, NHEA tables, and 2026 OEP files (including the 2014-2026 plan design workbook). It does **not** contain 2025 CPS ASEC, 2025 CMS OEP PUFs, PY2025 Exchange PUFs, KFF premiums, or CMS monthly effectuated enrollment.

| Input | Local path | Full SHA-256 | Source, lawful access, and vintage | Availability in `get_data.R` |
|---|---|---|---|---|
| 2025 CPS ASEC zip | `data/raw/census_asec/asec2025_2026-11-24/asecpub25csv.zip` | `318845a2b5e0034eb2973898de1738f4df0025727de38499e7669cb9c0deef0b` | Census (`https://www2.census.gov/programs-surveys/cps/datasets/2025/march/asecpub25csv.zip`); public domain | **Missing (needs download)** |
| 2025 CPS ASEC person CSV | `.../asec2025_2026-11-24/csv/pppub25.csv` | `06921fe83fc66c907e6c7b86b82255dc70458ee7d76258fc48297cb34f0c06b5` | Unzipped from `asecpub25csv.zip` | **Missing** |
| 2025 CPS ASEC household CSV | `.../asec2025_2026-11-24/csv/hhpub25.csv` | `b5b7351d5d4e5d79ff189f1d90096b16b2d4749671c14328ec6474cfe83ce116` | Unzipped from `asecpub25csv.zip` | **Missing** |
| 2025 CPS ASEC family CSV | `.../asec2025_2026-11-24/csv/ffpub25.csv` | `ec621eab68a11bd2358e72b01e3d42030ceec7d38d8f08ac5502417ee9a8d4f4` | Unzipped from `asecpub25csv.zip` | **Missing** |
| 2026 CPS ASEC zip (required by `health_spending/05_impute.R:22` before 2025 override) | `data/raw/census_asec/asec2026_2026-11-24/asecpub26csv.zip` | `fe819d0d2fc4470c282e76c247b8aa8b6054811619730307e9f2fe6186707d93` | Census (`https://www2.census.gov/programs-surveys/cps/datasets/2026/march/asecpub26csv.zip`); public domain | Yes (`rebuild`) |
| CMS 2025 OEP State-Level PUF CSV | `data/raw/cms_oep_2025_2026-11-25/unzipped/2025 OEP State-Level Public Use File.csv` | `31b0f8adb82f019a96d37c1e1bf259a0682a06ddd86f3c42db196da442ae8107` | CMS (`https://www.cms.gov/files/zip/2025-oep-state-level-public-use-file.zip`); public domain | **Missing (needs download)** |
| CMS 2025 OEP State x Metal PUF CSV | `data/raw/cms_oep_2025_2026-11-25/unzipped/2025 OEP State, Metal Level, and Enrollment Status Public Use File.csv` | `fb04e533df5cc400e1c74dacf498ba42e5bba1a17926edf5b3369e5f515ad6e4` | CMS (`https://www.cms.gov/files/zip/2025-oep-state-metal-level-and-enrollment-status-public-use-file.zip`); public domain | **Missing (needs download)** |
| CMS 2026 OEP State-Level PUF CSV (benchmarks only, never in 2025 base) | `data/raw/cms_oep_2026_2026-11-25/unzipped/2026 OEP State-Level Public Use File.csv` | `7955da4de327b1268956de0a6c62cd920db10b5da20af1ba78fdf763467e9a26` | CMS (`https://www.cms.gov/files/zip/2026-oep-state-level-public-use-file.zip`); public domain | Yes (`prompt_build_inputs.zip`) |
| CMS 2014-2026 OEP Plan Design Workbook | `data/raw/cms_oep_2026_2026-11-25/unzipped/2014-2026 OEP Plan Design Public Use File.xlsx` | `8ca18d264e2d76dcd8de38da5bc0dd1c907c4e4c4e54cd3a0548bc2790525b98` | CMS (`https://www.cms.gov/files/zip/2015-2026-oep-plan-design-public-use-file.zip`); public domain | Yes (`prompt_build_inputs.zip`) |
| CMS Annual Effectuated Enrollment (2016-2025) | `data/raw/cms_effectuated_enrollment_2026-11-25/Health_Insurance_Exchanges_Annual_Effectuated_Enrollment_Data_asof_20260421.csv` | `cbeee9acdfc1cafa543b4c33889836906d788386f3b1ede638ec5df2c204f716` | CMS (`data.cms.gov`, as of 2026-04-21); public domain | Yes (`prompt_build_inputs.zip`) |
| CMS Monthly Effectuated Enrollment (2016-2026) | `references/cms_effectuated/data_cms_gov/Health_Insurance_Exchanges_Monthly_Effectuated_Enrollment_Data_asof_20260505.csv` | `4611c6aa318499668440d7e5b76796d143eecfb895a38646b7eaa46d064c9eb0` | CMS (`data.cms.gov`, as of 2026-05-05); public domain; used for `T1A`/`T3` benchmarks | **Outside `get_data.R` (in `references/`)** |
| CMS Exchange PUF PY2025 Rate & Plan Attributes (optional rebuild) | `data/raw/cms_exchange_puf_py2025_2026-12-10/{rate-puf,plan-attributes-puf}.zip` | `rate`: `e39654a2f2d002e81a5fb5cbf795151ba55346b54f83bf906756889df69d42b0`; `plan`: `dcfe14c4be25c2db9d00e1fb013c83ae26af46bee49e889accc711325ef45a13` | CMS (`https://download.cms.gov/marketplace-puf/2025/`); public domain | **Missing (staged CSVs in git)** |
| Staged PY2025 state tiers & designs | `choice_model/data/exchange_py2025_{state_tiers,designs}.csv` | `tiers`: `03b241aac99dd7f3589c800805e793894b3bbdf27ca0414c3e0ec8ed850659ea`; `designs`: `1b83de38bf7af21f31d7c788a14e7e4c03bff5d5fd3dfc440a7a525b56dfc2f7` | Tracked in git | Tracked in git |
| Staged PY2026 state tiers, designs & rating areas | `choice_model/data/exchange_py2026_{state_tiers,designs,rating_areas}.csv` | `tiers`: `33029af46313c07e1a61c3e0a257c167408c2713c1f26ba7618c22c744377e1f`; `designs`: `eb745df33beae8e334480402929c119cbb106cc2a0f2dca54b76d595b776dd33`; `ra`: `6ac2acace8aa438d6baa9d386fc9fc49e776214716369571f1d255acf5ffd9bc` | Tracked in git | Tracked in git |
| KFF Marketplace Premiums by Metal Tier (2018-2027, 51 states) | `references/kff_marketplace_premiums/kff_average_marketplace_premiums_by_metal_tier_2018_2027.csv` | `04ac7e20eefc9105c6cd6e116713b8197bd0b4eecac4274d57add3eb323cca92` | KFF (`https://www.kff.org/affordable-care-act/state-indicator/average-marketplace-premiums-by-metal-tier/`); used for 21 SBEs in `T1B` | **Outside `get_data.R` (in `references/`)** |
| MEPS-HC 2022, 2023, 2024 FYC | `data/raw/meps/h{243,251,256}_2026-11-24/h{243,251,256}.dta` | `h243`: `34eabaf848b9f5c038282af500227b818187ee776c6f09ac026d2add48cf549e`; `h251`: `1de0133d0d5a4eeef1f08b60931e0d2669de1507007fd8fabdb84e1c0d15ffb5`; `h256`: `b87ef02472bc9118d8efd6b59adfb51f73496ca0b475d8cf224203d48966d151` | AHRQ (`meps.ahrq.gov`); statistical use only | Yes (`rebuild`) |
| NHEA 2024 Type of Service & State PHI | `data/raw/nhe/nhe_type_service_source_funds_2026-11-24/NHE2024.csv`; `nhe_state_residence_2026-11-24/PHI_PER_ENROLLEE20.CSV` | `NHE2024`: `74e80287bb5e946ad9f2637ee708266988716d2991af93ee0dc6e9c5747a3df3`; `PHI`: `d3e05837926cc84df5dc63059c51d9fb91ae2a6f70551b5d975da571807ac139` | CMS NHEA (`cms.gov`); public domain | Yes (`prompt_build_inputs.zip`) |
| PGM 2026, BSP Table 1, legal-status crosswalks, `settings.R`, `child_income_limits_2026.csv` | `pgm_r/output/baseline_2026/pgm_2026_r.csv`; `base_file/R/health_spending/bsp2010_table1.csv`; `base_file/R/legal_status/inputs/{ACS_BPL_Crosswalk,high_refugee_country_years_1982_2023}.csv`; `choice_model/settings.R`; `choice_model/data/child_income_limits_2026.csv` | `pgm`: `0cf7287c2ab8e625830190992160e70054b4ff9ac82ce250b1100a2696951704`; `bsp`: `8f24cccc03282ae1eb8a8d34a821cb756895410ed8b1de5a1ff968165b1c3bea`; `ACS_BPL`: `14ae7ea236f0667f13c94fdf24562ff905427f2e79e5fb498525d749fcfa65a0`; `refugee`: `e4cfbddea5620bceacbbc048f59dd55a10fdf846ab8f327f1fec725f55026838`; `settings`: `56bac5a094764d07f74904804d39ec1558955d21b74f785ad7bc82cdbaae9983`; `child_lim`: `df55a7faa283ce5624e79c9181378749fc43d19a6b876b4e6a71d1d0fa82ecb8` | Tracked in git; `tax_units/R/` and `choice_model/data/kff_ehbs_2025_esi_contrib.csv` also tracked | Tracked in git |
| DHS OHSS legal-status controls (FY2024/2025) | `data/raw/legal_status/ohss_*` (HTML + Excel yearbooks incl. Jan 2025 LPR) | Verified in `prompt_build_inputs.zip` | DHS OHSS (`ohss.dhs.gov`); public domain | Yes (`prompt_build_inputs.zip`) |
| SCF 2022 summary extract & BLS CPI-U (2021-2026) | `data/raw/scf_2022_2026-11-26/rscfp2022.dta`; `data/raw/bls_cpiu_2026-11-26/cuur0000sa0_2021_2026.csv` | `scf`: `ab53e33ede4fed467016812f2c6dcd767c5b3838d757eca5c2818797590b174a`; `cpi`: `5b26c26af4b5af6e659e83f9ecdae522c6ceb968317add0228bf1708d411f36e` | Federal Reserve (public); BLS Public Data API v2 `CUUR0000SA0` (public domain) | SCF via `rebuild`; CPI-U via `prompt_build_inputs.zip` |

**Fixed RNG seeds across the 2025 build:** `731` (`07_legal_status.R`), `20260415` (`08_health_spending.R`), `20261125` (`11_marketplace_adjust.R` and `family_seed`), `20261126` (`12_wealth.R`).

**Key vintage and mechanism notes:**
- `build_2025_v6.R` pairs 2025 CPS ASEC (**2024 annual income and 2024 taxes**, `run_pe_2025.py`) with 2025 interview coverage, 2025 HHS/Medicaid/PTC rules (2024 poverty guideline), 2025 health spending (MEPS 2022-24 / NHEA 2024 aged to 2025), 2025 CMS OEP targets, and CMS 2025 annual average effectuated enrollment (`22,085,132`) x under-65 share (`0.98302`) = `21.710M`.
- `build_2025_v6.R` keeps raw CPS weights (`MARSUPWT / 100`) and skips Medicaid undercount imputation (`cov_*_adj` starts equal to raw `cov_*`, then `adjust_marketplace()` updates `cov_marketplace_adj` and `cov_offmarket_adj`). It reuses 2024-vintage DHS OHSS controls.
- `build_2025_wealth.R` scales SCF 2022 wealth to 2025 dollars (`321.943 / 292.655 = 1.10008`). With `un_wealth = TRUE` (`04_utility.R:185-202`), liquid assets enter the uninsured payment cap (`cap = 1.042 * income + liq`, `paid = min(kappa * spend, cap)`), so wealth **can** affect choices where `billed > 1.042 * income`; setting `un_debt_theta = 0` removes only the unpaid-debt penalty term.
- `backcasts.R` fails explicitly via `stopifnot(all(file.exists(files_2025)))` if any 2025 file is absent; it never substitutes 2026 files.

### 2.3 Exact clean-checkout commands (NOT YET TESTED from a clean checkout)

Reproducibility from a clean checkout is **not claimed in Stage 1**. In Stage 2A, first verify the archived 2025 files and reproduce the saved v0.4.4 backcast from them; then run the clean rebuild in a separate scratch checkout without overwriting the pinned files.

```bash
set -euo pipefail

# 1. Stage 2026 small + rebuild inputs (MEPS, SCF, 2026 CPS, prompt_build_inputs.zip)
OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript get_data.R small --yes
OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript get_data.R rebuild --yes --download-only   # fetches MEPS, SCF, 2026 CPS, prompt_build_inputs.zip

# 2. Create PolicyEngine Python 3.13 venv matching requirements.txt
python3.13 --version
python3.13 -m venv base_file/policyengine/.venv
base_file/policyengine/.venv/bin/pip install -r base_file/policyengine/requirements.txt

# 3. Download, verify SHA-256, and extract the missing 2025 public files
mkdir -p data/raw/census_asec/asec2025_2026-11-24/csv data/raw/cms_oep_2025_2026-11-25/unzipped
curl -fsSL -o data/raw/census_asec/asec2025_2026-11-24/asecpub25csv.zip \
  https://www2.census.gov/programs-surveys/cps/datasets/2025/march/asecpub25csv.zip
curl -fsSL -o data/raw/cms_oep_2025_2026-11-25/2025-oep-state-level-public-use-file.zip \
  https://www.cms.gov/files/zip/2025-oep-state-level-public-use-file.zip
curl -fsSL -o data/raw/cms_oep_2025_2026-11-25/2025-oep-state-metal-level-and-enrollment-status-public-use-file.zip \
  https://www.cms.gov/files/zip/2025-oep-state-metal-level-and-enrollment-status-public-use-file.zip
# Verify zip SHA-256s before extracting (set -e fails immediately on mismatch)
printf '%s  %s\n' \
  "318845a2b5e0034eb2973898de1738f4df0025727de38499e7669cb9c0deef0b" "data/raw/census_asec/asec2025_2026-11-24/asecpub25csv.zip" \
  "4538f7f8797b1957fe50fa8834fc5eb5c6816ea5ea5d0acf74e84bdbf563c5c3" "data/raw/cms_oep_2025_2026-11-25/2025-oep-state-level-public-use-file.zip" \
  "36cfcdc601f1d573a3e02a1884c271f8ef14748352e10f3eab04d3a0dcc49f1c" "data/raw/cms_oep_2025_2026-11-25/2025-oep-state-metal-level-and-enrollment-status-public-use-file.zip" \
  | shasum -a 256 -c -
unzip -o data/raw/census_asec/asec2025_2026-11-24/asecpub25csv.zip hhpub25.csv ffpub25.csv pppub25.csv \
  -d data/raw/census_asec/asec2025_2026-11-24/csv
unzip -o data/raw/cms_oep_2025_2026-11-25/2025-oep-state-level-public-use-file.zip \
  -d data/raw/cms_oep_2025_2026-11-25/unzipped
unzip -o data/raw/cms_oep_2025_2026-11-25/2025-oep-state-metal-level-and-enrollment-status-public-use-file.zip \
  -d data/raw/cms_oep_2025_2026-11-25/unzipped

# 4. Optional: regenerate PY2025 plan/tier CSVs into a scratch folder and diff against tracked choice_model/data/
# (requires PY2025 rate-puf.zip and plan-attributes-puf.zip from https://download.cms.gov/marketplace-puf/2025/)

# 5. Rebuild 2025 population and wealth files in an isolated scratch checkout (15-35 min)
OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript base_file/build_2025_v6.R
OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/comparisons/build_2025_wealth.R
```

*(Clean-checkout note: running the `T1B` and `T3` external benchmark comparisons also requires downloading the two public CSVs listed in Section 2.2 that currently live outside version control under `references/`: CMS Monthly Effectuated Enrollment and KFF Average Marketplace Premiums by Metal Tier.)*

**Why a fresh rebuild cannot match the archived RDS SHA-256 byte-for-byte:** `base_file/R/health_spending/05_impute.R:121` and `08_health_spending.R:100` embed `Sys.time()` in `attr(p, "hs_meta")$models_created` (`"2026-12-28 20:05:03 EST"` in the pinned file). In Stage 2A, verify exact SHA-256 on the archived 0.4.4 pair first, then verify the clean rebuild against the archived pair by comparing keys, column names, row counts, weighted totals, and numeric values (max abs diff `<= 1e-10`), explicitly excepting `hs_meta$models_created`.

---

## 3. Audit of the 2025 Marketplace baseline shortfall (21.8M CMS vs 16.9M PROMPT)

Read-only inspection of `asec2025_persons_v6.rds`, `build_singles()`, `build_families()`, and `fm_observed_alt()` (following `10_premium_loop.R:82-90`) accounts for the full gap in mutually exclusive steps.

**External target to `asec2025` flag:** CMS February 2025 paid enrollment (all ages, as of 2026-05-05) is `21.77663M`. `11_marketplace_adjust.R` targets CMS 2025 **annual average** (`22.08513M`) x 2025 OEP under-65 share (`0.98302`) = `21.710M`, and achieves `21.62332M` under-65 `cov_marketplace_adj == 1` (`-0.087M` short; the lawful CPS nongroup pool is `21.84588M`, and the relabel optimizer balances level penalty against demographic targets before drawing by HIU per `11_marketplace_adjust.R:250-277`).

**Sequential mutually exclusive bridge from `asec2025` (`21.62332M`) to modeled 2025 MKT (`16.89557M`):**

| Sequential step (person weights, millions) | Change (M) | Remaining (M) |
|---|---:|---:|
| 1. `asec2025_persons_v6.rds`: under-65 `cov_marketplace_adj == 1` | | `21.62332` |
| 2. Held constant (singles `0.44843M`, families `0.37294M`) | `-0.82137` | `20.80195` |
| 3. Modeled singles assigned `ESI` (`0.24801M`) or `MCD` (`0.08659M`) | `-0.33459` | `20.46736` |
| 4. Modeled family reporters coded `OFF` with HISIM public eligibility (`pub == TRUE`, which includes reported Medicaid per `07_family_data.R:57-59,176`) | `-2.28501` | `18.18235` |
| 5. Modeled family reporters coded `ESI` or `MCD` who finish outside `MKT` (incl. `0.00319M` `ESI -> MCD`) | `-1.22763` | `16.95472` |
| 6. Modeled family reporters coded `MKT` who finish outside `MKT` (`UN`, `ESI`, `OFF`) | `-0.42822` | `16.52649` |
| 7. Modeled family members **without** `cov_marketplace_adj == 1` who finish in `MKT` (`OFF 0.14363M`, `UN 0.06414M`, `ESI 0.06411M`) | `+0.27188` | `16.79837` |
| 8. Residual to archived calibrated baseline in `results/v044/backcasts.csv` (`16.89557M`; Stage 2A will separate fitting, pooling, and shrinkage) | `+0.09720` | `16.89557` |

*(Pre-calibration modeled `MKT` of `16.79837M` = `7.91870M` singles + `8.87967M` families. Note that `0.01827M` family members coded `ESI` who finish in `MKT` remain inside Step 1.)*

**Income composition shift:** Step 4 removes low-income families whose members are HISIM Medicaid/CHIP-eligible, lowering the `100-150%` share and raising the `>400%` share relative to `asec2025` and CMS OEP. Unweighted `N` below counts observed pre-calibration assignments (it does not measure precision of predicted changes).

| FPL bin | Person-level `fpl_proj_mkt` (`21.62M`) share | Modeled assigned `fpl_proj` (`16.80M`) count / share | Unweighted N (observed) | CMS 2025 OEP share (`FPL_OTHR` in `>400%`) |
|---|---:|---:|---:|---:|
| `<100%` | 2.1% | `0.309M` (1.8%) | 104 | 2.3% |
| `100-150%` | 39.1% | `5.765M` (34.3%) | 2,090 | 44.8% |
| `150-250%` | 30.0% | `5.188M` (30.9%) | 2,194 | 28.1% |
| `250-300%` | 7.9% | `1.513M` (9.0%) | 664 | 7.0% |
| `300-400%` | 8.4% | `1.629M` (9.7%) | 708 | 7.3% |
| `>400%` | 12.4% | `2.395M` (14.3%) | 1,045 | 10.5% (`6.7%` known + `3.8%` `FPL_OTHR`) |

### 3.1 Verification of 2025-2026 external benchmarks

Verified against local CMS OEP CSVs, CMS Monthly Effectuated CSV (2026-05-05), and local KFF/ASPE files:

| Benchmark | Verified counts | Exact % change | Archived value | Note |
|---|---|---:|---:|---|
| June `MKT + OFF` (KFF / Mark Farrah) | `25.2M` to `20.5M` ("over 4.6M") | `-18.65%` (`20.5/25.2 - 1`) | `-18.0%` (`[-22%, -10%]`) | Retain `-18.0%` and old band for historical grade; show `-18.7%` to `-12.7%` (adding back all `1.5M` CMS subsidy removals: `22.0/25.2 - 1 = -12.70%`) as reference range |
| Feb paid `MKT` (CMS Monthly, 2026-05-05) | `21,776,626` to `19,169,147` | `-11.97%` | `-11.93%` (`19.2/21.8 - 1`) | ASPE's `22.1M` reflects an earlier snapshot before grace-period attrition |
| CMS OEP selections: All (`Total`/`All` row) | `24,319,713` to `23,130,860` | `-4.89%` | (new in 0.5) | Includes ages 65+ (`1.70%` in 2025, `1.79%` in 2026) |
| CMS OEP selections: `<=400%` FPL | `21,770,065` to `20,982,350` | `-3.62%` | `-3.6%` | `<100%` `-44.47%`; `100-250%` `-3.09%` (`100-138%` `+4.62%`, implied `138-150%` `-13.59%`, `150-200%` `-5.06%`, `200-250%` `-5.27%`); `250-300%` `-7.48%`; `300-400%` `+7.42%` |
| CMS OEP selections: `>400%` known (`400-500` + `>500`) | `1,636,769` to `1,069,295` | `-34.67%` | `-34.7%` (`[-55%, -35%]`) | `400-500%` `-44.35%`; `>500%` `-26.98%`. Always use national `Total` row (state sum omits `3,943` suppressed selections in 2026) |
| CMS OEP selections: `>400%` incl. `FPL_OTHR` | `2,549,648` to `2,148,510` | `-15.73%` | `-15.7%` | `FPL_OTHR` rose `+18.22%` (`912,879` to `1,079,215`); report both definitions |

---

## 4. Conditional observed-2026-prices test (`T1B`): price audit and dollar-year proposal

### 4.1 Price-matching audit

1. **Geography and rating areas:** `asec2025_persons_v6.rds` has no rating-area column (`ra_bench21` is absent). `T1A` prices every HIU at the state level using PolicyEngine `pe_slcsp_tu` (for the 14.42% of under-65 records in positive 1-person tax units; 22.84% of all under-65 records have nonpositive `pe_slcsp_tu`) and `03_singles_data.R`'s state weighted median `base21` (`$447.51/mo` mean across 51 states in 2025; `$540.78/mo` in 2026) otherwise, plus PY2025 state tier ratios.
2. **Why PolicyEngine cannot be the primary 2025-to-2026 price-growth source:** PolicyEngine switched its rating-area mapping to CMS geographic areas starting in 2026 (`state_rating_area_cost.yaml`). Across the 30 states present in both PY2025 and PY2026 CMS Exchange Rate PUFs, PolicyEngine benchmark growth differs from CMS PUF growth by more than 3 pp in **20 of 30 states** (mean absolute gap `4.8 pp`, with NH `+14.5 pp`, MS `+11.0 pp`, AZ `+10.7 pp`, TX `-8.8 pp`). By contrast, KFF's local 51-state premium table (`kff_average_marketplace_premiums_by_metal_tier_2018_2027.csv`, SHA-256 `04ac7e20...`) matches CMS PUF growth within `1.69 pp` mean absolute gap across those 30 states (ratio of 2025-selection-weighted mean benchmarks: CMS `+29.47%`, KFF `+29.5%`, PolicyEngine `+26.8%`; 2025-selection-weighted mean of CMS state growth rates is `+29.45%`).
3. **CMS PUF platform shift and KFF weight vintage:** CMS Rate PUFs cover 31 states in PY2025 and 30 in PY2026 (Illinois moved to SBM in 2026). In `exchange_py2026_state_tiers.csv`, the 21 SBE states receive a **2026-OEP-weighted** HC.gov fill (`0.719457` Bronze, `0.979637` Gold), which imports 2026 outcome weights. CMS PUF state figures themselves use **no enrollment weights** (unweighted rating-area means). KFF's state averages are weighted by county plan selections, and neither KFF's page nor `kff_notes.txt` specifies which year's county selections weight the 2026 quotes; therefore, the 51-state hybrid and KFF-only runs are **conditional on unconfirmed KFF county weight years**, whereas the 30-state matched CMS PUF subset carries verified zero enrollment weights.

### 4.2 Proposed `T1B` specification and dollar-year conversion (for owner approval)

**Label:** Designate `T1B` as a **`T1A`-relative conditional price-proxy experiment**. It replaces `T1A`'s solved equilibrium premiums with observed 2026 gross price proxies while keeping the entire calibrated 2025 base fixed (`asec2025_persons_v6.rds`, which pairs **2024 annual incomes/taxes and 2024 poverty guidelines** with **2025 prices, health spending, and ESI contributions**). It does not construct a literal single-year economy (which would require rescaling MAGI, disposable income, guidelines, contributions, taxes, spending, assets, and consumption floor simultaneously) and cannot isolate a pure demand error.

**Recommended design (Option A: deflate observed 2026 prices to 2025 coverage-year dollars via CPI-U, using 30 CMS PUF + 21 KFF state price proxies):**

- **CPI-U deflator:** BLS `CUUR0000SA0` (`data/raw/bls_cpiu_2026-11-26/cuur0000sa0_2021_2026.csv`): **2026 Jan-Oct mean (`332.7694`) / 2025 annual M13 (`321.943`) = `1.03362831`**. Note October 2025 is missing in BLS; Jan-Sep matched months give `1.0335`, and `LIT_CPI_2026H1 / 321.943` gives `1.02727553` (recorded as a named sensitivity; any later full-year 2026 CPI-U update requires a dated amendment).
- **Observed 2025-to-2026 state benchmark growth (`g_s_real = g_s_nom / 1.03362831`):**
  - **30 matched HealthCare.gov states (zero enrollment weights):** `bench21_monthly_2026 / bench21_monthly_2025` from CMS Rate PUFs (unweighted rating-area mean of age-21 SLCSP).
  - **21 remaining states including Illinois (KFF county-selection weight year unconfirmed):** `Average Benchmark Premium 2026 / 2025` from KFF (`kff_average_marketplace_premiums_by_metal_tier_2018_2027.csv`, county plan-selection weighted age-40 SLCSP; document aggregation difference vs PUF). Obtainable publicly from `https://www.kff.org/affordable-care-act/state-indicator/average-marketplace-premiums-by-metal-tier/` (non-commercial research/citation terms; fail loudly or mark the 21-state arm unavailable if the CSV is absent, never substitute 2026 CMS averages silently).
  - **Frozen national formula (`T1B-1`):** Compute the 2025-OEP-selection-weighted mean of the 51 state benchmark relatives (`g_s_nom`, never pooling age-21 and age-40 dollar levels) and divide by `1.03362831`, yielding **`1.221633`**. Report a separate 30-state matched-CMS-only subset alongside where verified zero outcome weights are required.
  - **Sensitivities:** Full 51-state KFF ratios, and PolicyEngine `pe_slcsp_tu` state ratios.
- **Observed 2026 state tier ratios:** Use CMS PUF `ratio_B` and `ratio_G` for the 30 matched HC.gov states and KFF's state-specific `Lowest-Cost Bronze / Benchmark` and `Lowest-Cost Gold / Benchmark` for the 21 remaining states (eliminating `exchange_py2026_state_tiers.csv`'s known 2026-OEP-weighted SBE fill; note step 3 also changes the relative-price source in those 21 states from PY2025 HC.gov average to KFF state ratios).
- **Implementation mechanics:** Freeze `T1A`'s calibrated shifters, offers, eligibility, weights, incomes, 2024 guidelines, and family structure. Keep the PY2025 benchmark as the scaling base: multiply `bench_own` (singles) and `base21` (families) on all tiers on and off exchange by each state's factor, then recompute PTCs, tier caps, and CSR eligibility consistently under `schedules$current_law_2026`.
- **Four-step decomposition (separates overall price level, state dispersion, relative tier ratios, and plan designs):**
  1. `T1B-1` (**National real benchmark level only**): Apply the single national real benchmark factor (`1.221633`) across all 51 states, retaining each state's `2025 tier_ratio * (phi_t / phi_S)` from `T1A`'s solved equilibrium and PY2025 designs.
  2. `T1B-2` (**State-specific real benchmarks**): Replace `1.221633` with the 51 state `g_s_real` factors, still retaining `2025 tier_ratio * (phi_t / phi_S)` from `T1A` and PY2025 designs.
  3. `T1B-3` (**Observed 2026 relative tier ratios**): Replace the whole `2025 tier_ratio * (phi_t / phi_S)` product with observed 2026 state tier ratios (30 CMS + 21 KFF), holding PY2025 designs fixed.
  4. `T1B-4` (**Realized PY2026 plan designs**, conditioned secondary diagnostic): Swap in CPI-deflated PY2026 designs (`D / 1.03362831`, `M / 1.03362831`, `c1` unchanged) and recompute OOP moments separately, disclosing that CMS enrollment-weighted deductibles embed 2026 selections.

**Rationale for recommending Option A over reflating the 2025 base to 2026 dollars:** Option A holds the entire `T1A` calibrated baseline fixed so every step `T1A -> T1B-1 -> T1B-2 -> T1B-3 -> T1B-4` is an exact, clean contrast, whereas reflating 2024 incomes/taxes/guidelines/spending would introduce multiple base-file rescaling assumptions unrelated to observed 2026 premiums.

---

## 5. ARPA 2021-22 (`T3`): infeasibility finding, missing inputs, and available evidence table

### 5.1 Feasibility determination

A like-for-like PROMPT simulation of the 2021-22 ARPA credit introduction is **infeasible in 0.5** and is omitted as a simulation test:

1. **Missing local inputs (publicly downloadable, but requiring new pipeline construction):**
   - 2021 CPS ASEC (`asecpub21csv.zip` missing locally; `asec2020` reflects pre-COVID 2019 income and March 2020 coverage).
   - 2020 and 2021 CMS OEP PUFs (local `references/cms_oep_puf/` starts at 2022) and PY2021-PY2022 CMS Exchange Rate/Plan Attributes PUFs (local folders have PY2017, PY2020, PY2023, PY2025, PY2026).
   - PolicyEngine 2020/2021 builder (`run_pe_2021.py` not built; requires verifying 2020-21 pandemic rules including FFCRA Medicaid freeze and ARPA §9663 UI-recipient 133% FPL zero-dollar silver eligibility).
   - 2020-21 MEPS/NHEA spending, KFF EHBS contributions, SCF 2019 wealth, and 2020-21 DHS OHSS legal-status controls.
   - *(Optional separate context, not required for simulation:)* ACS 1-year direct-purchase coverage (local `data/raw/acs_pums_{2019,2022,2023,2024}_*` hold only `download_info.txt`; ACS 2020 used experimental COVID weights and 2021 is not downloaded).
2. **No credible static counterfactual:**
   - **2021** combined retroactive full-year tax eligibility with an April 1, 2021 HealthCare.gov application rollout, a 6-month COVID Special Enrollment Period (Feb 15 to Aug 15, 2021), `$80M` in FY2021 federal Navigator grants (CMS newsroom, `https://www.cms.gov/newsroom/press-releases/hhs-announces-largest-ever-funding-allocation-navigators-releases-final-numbers-2021-marketplace`), the 2021-only UI-recipient 133% FPL provision, and the FFCRA Medicaid continuous-enrollment freeze (Mar 2020 to Mar 2023).
   - **2022** was the first full calendar year of enhanced credits, but remained under the Medicaid continuous-enrollment freeze, tight post-COVID labor markets, and state platform shifts (KY, ME, NM moved to SBM).
   - **Unavailable public breakdown:** CMS annual and monthly paid effectuated files publish **no income bands**. Do not manufacture paid enrollment by income.

### 5.2 Available CMS paid-enrollment evidence table (2019-2023, verified December 30, 2026)

Sources: Annual columns from `Health_Insurance_Exchanges_Annual_Effectuated_Enrollment_Data_asof_20260421.csv` (`cbeee9ac...`); February and December columns from `Health_Insurance_Exchanges_Monthly_Effectuated_Enrollment_Data_asof_20260505.csv` (`4611c6aa...`). Universe: all ages, 50 states + DC (`State == "Total"`, `Platform == "All"`). Note denominator units: **`Avg APTC` is per APTC recipient; `Avg gross` and `Avg net` premiums are per effectuated enrollee** (do not subtract one from the other directly).

| Year | Annual avg paid | YoY (%) | Feb paid (monthly) | Dec paid (monthly) | APTC paid (% of paid) | CSR paid (% of paid) | Avg gross prem ($/mo, all enrollees) | Avg APTC ($/mo, APTC recipients) | Avg net prem ($/mo, all enrollees) | Policy & platform context |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---|
| 2019 | `9,810,613` | `-0.9%` | `10,433,850` | `9,119,195` | `8,515,524` (87%) | `5,036,544` (51%) | `$591.26` | `$512.11` | `$146.76` | Pre-COVID, original ACA schedule |
| 2020 | `10,346,079` | `+5.5%` | `10,511,082` | `9,912,091` | `8,922,443` (86%) | `5,175,658` (50%) | `$576.00` | `$492.73` | `$151.07` | COVID shock; FFCRA Medicaid freeze starts Mar 2020; NV to SBM |
| 2021 | `11,734,931` | `+13.4%` | `11,034,220` | `12,209,763` | `10,323,574` (88%) | `5,862,647` (50%) | `$574.16` | `$508.73` | `$126.62` | **ARPA enacted Mar 11; HC.gov Apr 1 rollout; 6-mo SEP; UI 133% rule; NJ/PA to SBM.** HC.gov `8,090,005` + SBE `3,644,926`. Mar (`11.06M`) to Oct peak (`12.40M`): `+12.0%`; Mar to Dec: `+10.4%` |
| 2022 | `13,477,029` | `+14.8%` (`+30.3%` vs 2020) | `13,538,280` | `13,518,990` | `12,153,240` (90%) | `6,573,167` (49%) | `$580.79` | `$504.13` | `$126.17` | **First full year of ePTC**; UI rule expired; Medicaid freeze active; KY/ME/NM to SBM. HC.gov `9,536,499` + SBE `3,940,530`. Feb 2022 vs Feb 2021: `+22.7%` |
| 2023 | `16,153,121` | `+19.9%` | `15,302,810` | `17,366,113` | `14,793,073` (92%) | `7,832,994` (48%) | `$593.15` | `$519.56` | `$117.34` | IRA extension; family-glitch fix; Medicaid unwinding starts Apr 2023 |

*(Stage 2A will generate the full state-by-platform table with switcher indicators programmatically from the two local CSVs and append published Census ACS 1-year direct-purchase totals in a separate table.)*

---

## 6. Calibration-overlap audit

Verified against `choice_model/calibration/moments.R`, `choice_model/settings.R`, and `docs/methods.md` Section 12:

- **`beta_age_values` (7 knots) + `beta_fpl_eta` (`0.8740`):** Fit to Tebaldi (2025) Table 3 row 3 (`+$120/yr` in 2014-17$, restated to `$165.56` in 2026H1 CPI-U), Tebaldi Online Appendix S2/S3, and CommCare FHS (2019, `+$39/mo` FY2011 -> `$688.09/yr` 2026H1 CPI-U). Zero direct overlap with `T1A`, `T1B`, `T4`, `T5`, `T6B`, `T6C`. **Adjacent to `T6A`** (same paper and demand model; row 4 itself was never fitted).
- **`mu` (`MKT = OFF = 0.35`, family `ESI = PUB = 0.5`):** `0.35` imported from Saltzman (2019) Table 12 (Saltzman retired from held-out checks). Shapes `T6A` and `T4` metal shifts.
- **`offer_kappa_size`:** Fit to Abraham, Feldman, and Graven (2014) Table 3. Zero overlap with `T1A`-`T6C` (all hold offers fixed except `T2` Run 3).
- **Base-year shifters (`delta`, `tau`):** Level calibration only. `T1A` uses 2025 controls only (zero 2026 outcome data). `T4` uses 2026 base (already silver-loaded, handled by stripping broad loading out).
- **Outside scores (CBO/Urban/RAND):** Never fitted (`AGENTS.md` Rule 1). CBO baseline population/coverage levels and Medicaid outlays enter baseline levels and alignment only.

---

## 7. Proposed claim-review trigger ("When a miss changes a claim")

All figures below are PROMPT permanent enhanced-credit scenarios from v0.4.4 (`citable`, independent of CBO's score). Full employer response is a long-run equilibrium; gradual is an implementation sensitivity. Both come from `results/v044/permanent_credits_2026_2036.csv` and `results/v044/permanent_credits_gradual_2026_2036.csv` (aligned projection commands in `docs/results_and_known_problems.md`, projection solver limits `prem_joint_stall_tol = 1e-4`, `offer_outer_tol = 5e-4`). Note that the standalone 1-year fixture (`choice_model/tests/expected_answers.csv`, tighter solver tol `1e-5`/`1e-5`) gives `3.074639924M` and `$42.10852051B`; always compare projection sensitivities against projection endpoints and 1-year sensitivities against 1-year endpoints so solver tolerance alone never trips a review.

### 7.1 Authoritative review formula, exact v0.4.4 centers, and proposed symmetric margins

Because the central full-response estimate sits on one edge of the full-vs-gradual employer range, using the employer range alone as the trigger would trip mechanically on any small downward coverage move or upward cost move. We keep the full-vs-gradual employer range as a separate implementation comparison and propose **authoritative symmetric materiality formulas around each solver's exact full-response center**: trigger if `|sensitivity - center| > margin` (strict inequality at full saved precision, matching standalone 1-year sensitivities to standalone centers and projection sensitivities to projection centers) or if the sign-reversal rule fires.

**Policy rationale for proposed margins (for owner approval or adjustment):** `0.75M` insured is a proposed materiality judgment (`~24%` of PROMPT's central CY2026 gain, large enough to change the headline coverage takeaway); `$6.0B` one-year cost (`~14%` of central) and `$60.0B` nine-year cost (`~13%` of central, roughly `40%` of the `$142B` nine-year PROMPT-CBO gap) represent shifts large enough to alter fiscal-policy conclusions.

| Reference, solver, and unit | Exact full-response center | Employer range (full to gradual) | Proposed margin | Resulting exact lower / upper bounds |
|---|---:|---|---:|---|
| **Standalone CY2026 insured (M)** (`expected_answers.csv`) | `3.074639924` | *(see projection row)* | `0.75M` | `2.324639924` / `3.824639924` |
| **Projection CY2026 insured (M)** (`permanent_credits_2026_2036.csv`) | `3.07464247` | `3.07464247` to `3.55832336` | `0.75M` | `2.32464247` / `3.82464247` |
| *(Memo: Projection CY2027 aligned insured, M)* | `3.31450274` | `3.31450274` to `3.73449350` | *memo* | *Tracked alongside CY2026* |
| **Standalone CY2026 net federal cost ($B)** (`expected_answers.csv`) | `42.10852051` | *(see projection row)* | `$6.0B` | `36.10852051` / `48.10852051` |
| **Projection CY2026 net federal cost ($B)** (`permanent_credits_2026_2036.csv`) | `42.10856071` | `38.08606280` to `42.10856071` | `$6.0B` | `36.10856071` / `48.10856071` |
| **Projection FY2027-35 nominal net cost ($B, 9-row `net_fy_b` sum)** | `468.11494971` | `441.88984381` to `468.11494971` | `$60.0B` | `408.11494971` / `528.11494971` |

*(Fixed-offer 2026 is reported as a separate structural sensitivity in `T2` Run 2. Note that the standalone gradual fixture in `expected_answers.csv`, `credits_permanent_gradual`, evaluates year 5 [`+3.44M`, `$39.0B`], whereas the projection table's 2026 gradual row is year 1 [`+3.56M`, `$38.1B`]; never compare the two across years. Temporary enhanced credits `+3.40M`, `+$39.8B` share the same household demand parameters and enter owner review automatically if permanent credits trigger review.)*

### 7.2 Trigger scope and named sensitivities

1. **Trigger condition:** Any candidate sensitivity marked **`can trigger`** below where `|sensitivity - center| > margin` strictly against its named solver and endpoint, **or** where a plausible sign reversal occurs on insured, Marketplace, ESI, or net federal cost in a `can trigger` run, flags that claim for owner review. Sensitivities marked **`report only`** are reported prominently alongside central estimates (including any sign reversal if one occurred) without mechanically firing the review trigger on their own. **Pre-registered `<=400%` diagnostic trigger:** Separately from the arbitrary `0.75x`/`0.50x` stylized scalings, a `material miss` in `T4`'s `250-300%` credit-receiving bin (`|PROMPT - 7.9%| > 7.0 pp`) or an unexplained `> 10 pp` gap in `T1A`'s matched February paid Marketplace contrast (`-23.1%` vs `-11.97%`) automatically flags the `<=400%` demand assumption for explicit owner review in Stage 3/4 alongside the stylized stress test.
2. **Pre-specified candidate sensitivities (Stage 3, without refitting production v0.4.4):**

| Candidate sensitivity | Trigger class | Solver & matched reference center(s) | Trigger margin(s) | Basis |
|---|---|---|---|---|
| **All-income demand attenuation stress test:** scale all seven `beta_age_values` uniformly by `0.75` and `0.50` (scalar `beta` is inactive with age knots) | **`report only`** | Standalone 1-yr (`3.074639924M`, `$42.10852051B`) | Report gap vs `0.75M` / `$6.0B` (stylized; does not auto-trigger) | Stylized all-income stress test motivated by `<=400%` diagnostics in `T1A` and `T4`; no published causal estimate pins down 2026 attenuation |
| **Income-slope / `>400%` responsiveness:** unclamp `beta_fpl_hi = 600%`, and evaluate `beta_fpl_eta` at `[0.762, 0.991]` (v0.3 conditional 95% CI from `calibration_and_evidence.md` reused around `0.87402563`) | **`can trigger`** | Standalone 1-yr (`3.074639924M`, `$42.10852051B`); projection 9-yr (`$468.11494971B`) if projected | `0.75M`, `$6.0B` (1-yr); `$60.0B` (9-yr) | Anchored to Tebaldi S2/S3 estimation interval and `T1A` `>400%` evidence |
| **Baseline 2026 Marketplace level:** `base_align_mkt_u65 = 16.6` (vs default `NA`, `15.465M` total under-65 MKT) | **`can trigger`** | Standalone 1-yr (`3.074639924M`, `$42.10852051B`) and projection 9-yr (`$468.11494971B`) | `0.75M`, `$6.0B` (1-yr); `$60.0B` (9-yr) | Anchored to CBO Pub. 62539 under-65 Marketplace baseline count (known problem #10) |
| **Premium-growth path and combined sensitivity:** vary projected nongroup premium growth between PROMPT baseline and CBO reconstructed baseline (`docs/cbo_and_our_number.html`), alone and combined with gradual vs full employer response | **`can trigger`** | Projection 1-yr (`3.07464247M`, `$42.10856071B`) and projection 9-yr (`$468.11494971B`) | `0.75M`, `$6.0B` (1-yr); `$60.0B` (9-yr) | Anchored to CBO 2025 vs CMS PY2026 baseline premium reconciliation |

3. **Owner action:** Widen the published range with the mechanism stated next to the estimate, or suspend citation status until 0.6. No single enrollment miss changes citation status automatically.

---

## 8. Owner decisions recorded before Stage 2A

Owner authorization received December 30, 2026 to adopt all five recommendations below, freeze Stage 1, and execute Stages 2A, 3, and 4:

1. **Feasibility and scope:** Confirmed Section 1, omitting ARPA 2021-22 simulation (`T3`, delivering the evidence table) and deferring `O1`-`O5` to 0.6.
2. **`T1B` price source and steps:** Approved Option A (30 CMS PUF with zero enrollment weights + 21 KFF with unconfirmed county-selection weight years, CPI-U `1.03362831`, 4-step decomposition with frozen national factor `1.221633` and 30-state matched-CMS subset).
3. **Grading rules in [v05_stage1_test_records.md](v05_stage1_test_records.md):** Confirmed marking `T1A` June `MKT+OFF`, `T6A`, `T6B`, and `T6C` as `partially comparable / diagnostic` (preserving historical grades without issuing new post-result binary grades) and marking `T4` `300-400%` as `inconclusive` (grading `250-300%` with explicit policy tolerances if study denominator is verified matched).
4. **Claim-review trigger:** Approved the authoritative formula, symmetric materiality margins in Section 7.1 (`0.75M`, `$6.0B`, `$60.0B`), the `can trigger` vs `report only` classification and matched solver endpoints in Section 7.2, and the separate `<=400%` diagnostic trigger (`T4` `250-300%` material miss or `T1A` February paid gap `> 10 pp`).
5. **Clean-checkout test:** Confirmed reproducing archived v0.4.4 backcasts from the pinned 2025 pair first, then running an isolated clean rebuild in Stage 2A compared on data contents (excepting `hs_meta$models_created`).
