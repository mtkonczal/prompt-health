# Validation scorecard, wave 2: D34 ACS age test on v0.2 (decisions)

Registered December 11, 2026, before any v0.2 value for this test is computed. This reruns the held-out ACS age-by-income test first registered for v0.1.10 under D34. Every endpoint, margin, universe, exclusion, variance rule, verdict rule and vintage-bias direction stays exactly as in `docs/research/decisions/aca_acs_age_test_decisions.md`, including its implementation addendum and run note (`d159e59`, `f6eb14c`, `44aad15`). This file records only the choices a v0.2 port forces.

The model is the locked v0.2 config (`v02_literature.R`, SHA-256 `9ce8923c...d079`), unchanged. No result here can change a parameter, margin, config, lock or status of record (D28). Phase 3 is still awaiting the owner's ruling, and this run does not bear on it. Scope is A1, A2 and their registered sensitivities only: not the ACS size test, MEPS-IC or CMS-64.

**Not blinded.** Seen before this registration:
- the v0.1.10 results (A1 0.352 against ACS 0.353, pass; A2 0.487 against ACS 0.413, inconclusive) and every ACS value in `aca_acs_age_test_results.md`, including the sensitivities and the band shares;
- wave 1's P2 on v0.2: 22.1% of the enhanced Marketplace stock aged 55-64, against CMS 24.4%;
- the base-composition diagnostic (`base_composition_diagnostic_2026-12-11.md`): v0.2's modeled Marketplace stock is too young against OEP (ages 18-25 about +4 pp, 35-54 about -5 to -6 pp, 55-64 close);
- all of `validation_scorecard_d34_wave1_2026-12-11.md` (wave 1 on v0.2: P1 16.7%, P3, S1, S2, E1 and E2, and the 14.634M and 20.112M Marketplace totals). E1 shows v0.2's 400%+ Marketplace response is smaller than v0.1.10's (41.3% against 62% on the 2026 base);
- all of `base_composition_diagnostic_2026-12-11.md`, including its 400%+ stage shares (29.6% of the 2026 labeled stock above 400% on annual income);
- all of `phase3_d82a_results_2026-12-10.md`, including the Tebaldi age gap (+1.74 pp, ages 26-37 minus 56-64).

No v0.2 A1 or A2 analog, at any cutoff, has been computed or read.

## Model side

- **Input.** The wave 1 shared run: `choice_model/output/d34_v02/person_level_2026.csv` from `06_d34_person_level_2026.R` (2026 v6 areas base, calibrated on `current_law_2026`, `enhanced` solved, offers fixed). SHA-256 at registration: `056f92b023abbb95c38698c3ab16feafea11ffa573192d87eb55db6a1effc539`. The script stops unless the file has this hash and its totals match `market_totals.csv` at 1e-9 relative (Marketplace and individual market, both arms). If either check fails, the 06 script is rerun first, the new hash goes into a dated addendum before the model-side script runs, and the memo says so.
- **New script** `choice_model/validation_v2/d34_v02/acs_model_side_v02.R`. It reads no ACS file. It writes `model_side.csv` and `model_jk.csv` to `results/validation_v2/d34_v02/acs/`, in the v0.1.10 schema, with every row the ACS script reads:
  - `A1_mkt_plus_offexchange` and `A1_marketplace_only` (scen: `share_50_64_of_all_ages`, `people_m_all_ages`; A1 base rows as in v0.1.10);
  - `A2_mkt_plus_offexchange` and `A2_marketplace_only` (scen_minus_base: `net_people_m_<band>`, `net_people_m_all_ages`, `share_50_64_of_net_change`);
  - the off-exchange component rows;
  - at `ge350_annual`, `ge400_annual`, `ge450_annual`.

  The v0.1.10 descriptive kinds (`level`, `change`, `endpoint_candidate`, `age_distribution_ge400`) are not produced; the ACS script does not read them.
- **Analogs, as registered for v0.1.10.**
  - Individual coverage = Marketplace (`mkt_scen`, `mkt_base`) plus off-exchange (`off_scen`, `off_base`).
  - A1 = enhanced-arm (`scen`) share aged 50-64 of under-65 individual coverage at annual FPL >= 400, also at 350 and 450.
  - A2 = net enhanced minus current-law change by age band at the same cutoffs. Bands use own age: 0-18, 19-34, 35-49, 50-64.
  - Marketplace-only figures are reported beside them.
  - Rows with missing `fpl` are excluded, as in v0.1.10. The script stops if any modeled person is 65 or older.
- **Universe.** Modeled people only, as in v0.1.10. All held-constant people are excluded (0.584M of them hold Marketplace coverage), as v0.1.10 excluded its held-constant people.
- **Code reuse.** The household tabulation, `stats()` and the jackknife block are copied verbatim from `acs_model_jk.R`. Only the lines that build the person-level table from the wide CSV differ, each tagged `# PORT:`, and the results memo reports the diff. The script is committed before it runs.
- **No level alignment.**

## Estimand differences (disclosed beside every verdict)

1. **Offers held fixed.** v0.1.10 scored enhanced credits with the permanent employer-offer response (`offers = list(mode = "perm")`, mixing offer states). v0.2 holds offers fixed (D80 convention, `solve_premiums`). Offer-driven moves into individual coverage are absent from v0.2's A1 and A2.
2. **Base file and model.** v0.1.10 used `asec2026_persons_v4.rds` and the d72 preset. v0.2 uses `asec2026_persons_v6_areas.rds` and the locked config. Two changes bear directly on the age mechanism:
   - **Benchmarks.** v0.2 prices from rating-area benchmarks (`ra_bench21`, `03_singles_data.R:52-56`; `07_family_data.R` attaches the `ra_*` columns). The benchmark sets the age gradient of the credit above 400%.
   - **Utility.** v0.2 uses utility form "2021", the GNL kernel and the D82a parameters.
3. **FPL concept: the same in both.** Checked before writing this: in v0.1.10's `acs_model_side_offexchange.R`, singles carry their own `db$fpl` and family members carry `hb$fpl[mem$h]`. In both models, `fpl` is `pe_aca_magi_fpl_pct`:
   - for singles, `03_singles_data.R`;
   - for HIUs, the HIU head's value (`07_family_data.R:63`, same line at tag `archive/v0.1.10-d72`).

   The wave 1 person table uses the same assignment (`s$fpl`, `h$fpl[mem$h]`). So both models take the same code path: annual tax-unit MAGI over the HHS guideline, assigned at the HIU head for family members. There is no HIU-versus-tax-unit difference between the two columns. The column comes from each base file. The v0.2 file's guideline vintage (2025 guidelines for 2026 coverage) is guarded in `00_params.R`. v0.1.10 assumed the same vintage, hard-coded, without a guard.
4. **Household id.** v0.1.10 used `tu_id %/% 100`; the v0.2 table uses `pid %/% 100`, which the 06 script verified equals `PH_SEQ` in the base file. Both give the CPS household.

## Jackknife

Exactly as `choice_model/analysis/acs_model_jk.R`:
- Households are `PH_SEQ` over all rows of the person table (all modeled people, any FPL), sorted ascending.
- `set.seed(20261207)`; the half split is drawn first (unused), then `jkg = sample(rep(1:20, length.out = n_hh))`.
- Household-level sums by side, age band and cutoff. The same `stats()` statistics, including the band shares for both endpoints.
- Variance (G-1)/G times the sum of squared deviations of each delete-a-group estimate from the full-sample estimate, no reweighting, conditional on the locked parameters. This is a lower bound, as registered.
- Guards: every full-sample value in `model_jk.csv` equals `model_side.csv` at 1e-9, as in v0.1.10, and all SEs are finite and positive. `n_hh` is reported.

`model_side.csv` and `model_jk.csv` are committed before the ACS script runs, as the ACS script's git guard requires.

## ACS side

- **New script** `choice_model/validation_v2/d34_v02/acs_age_test_v02.R`: a copy of `choice_model/analysis/acs_age_test.R` at `44aad15` (md5 `cdcc6bc9edbd7dfafd86a0717553a636`, the version that produced the registered results). Every changed line is tagged `# PORT:`. Only these change:
  - the model input paths and output directory;
  - the cache directory, `choice_model/output/acs_age_test_v02/`;
  - the script path in the cache key (`SCRIPT_MD5`);
  - the protocol label in the manifest;
  - the registered-value guard.
- **Two modes, one script.** A first argument selects the mode.
  - `v0110` reads the committed `results/aca_ptc_reconciliation/acs_test/model_side.csv` and `model_jk.csv`, writes to `choice_model/output/acs_age_test_v02/portcheck/`, and keeps the 0.352 / 0.487 guard.
  - `v02` reads and writes `results/validation_v2/d34_v02/acs/`.
- **Registered-value guard.** The v0.1.10 script stops unless the model analogs round to the 0.352 and 0.487 registered in its decisions file before the ACS run. To keep that protection, the v0.2 model values are registered the same way: after the model-side run and before any ACS run, a dated addendum to this file records the v0.2 A1 and A2 values at full precision, their JK SEs, and the SHA-256 of the v0.2 `model_side.csv` and `model_jk.csv`. In `v02` mode the guard checks the 3-dp values and both hashes against that addendum. The constants go into the script before the port check, so that both runs share one script md5 and one cache build.
- **Data.** ACS data, cache build and guards are unchanged. The cache is keyed by the new script's md5, so it rebuilds from `data/raw/acs_pums_{2019,2023,2024}_2026-12-07/` under the same SHA-256 guards. The weighted totals must equal v0.1.10's `acs_guard_report.csv` (328.2M, 334.9M, 340.1M).
- **Port check, before the v0.2 run.** The ported script in `v0110` mode, fed the committed v0.1.10 model files, must reproduce the committed v0.1.10 `acs_endpoints.csv` byte for byte. `acs_sensitivity.csv`, `acs_cells.csv`, `acs_a2_decomp.csv`, `acs_missing_povpip.csv` and `acs_guard_report.csv` are also compared and reported. The manifest differs only in run fields and `protocol_commit`.
  - If `acs_endpoints.csv` does not match, the v0.2 run does not start. The cause is reported, and only a plumbing fix is allowed.
  - If another output file differs, the difference is reported in the memo and the run proceeds only if it is plumbing (paths or labels), not arithmetic.
  - Any edit to the ported script after the port check changes its md5, so the port check is rerun before the v0.2 run.
- **Unchanged rules.** As in the v0.1.10 decisions and addendum:
  - margins: A1 ±5 pp, A2 ±10 pp;
  - verdicts on the combined ACS plus model JK interval, with ACS-only beside;
  - the A2 positivity precondition;
  - missing `POVPIP` excluded and reported;
  - vintage-bias directions. Both models run at 2026 prices, so the A1 and A2 directions apply unchanged.

## Report

- One table: v0.1.10 (registered result) beside v0.2 for A1 and A2, with intervals and verdicts, every registered sensitivity, and the estimand differences above in the table note.
- Results go to `results/validation_v2/d34_v02/acs/`. The v0.2 columns of `d34_acs_age_a1` and `d34_acs_age_a2` in `results/validation_scorecard.csv`, and the HTML scorecard, are updated from these files. `v02_detail` notes that the ACS comparator was seen before the v0.2 run, and `protocol_commit` names the wave 2 commit.
- One registered v0.2 run. Plumbing fixes (paths, argument names) are listed in the results memo. No input column is recoded.

## Addendum 1, December 11, 2026: v0.2 model analogs (before any ACS run)

`acs_model_side_v02.R` (committed `fe258d1`) ran once, exit 0. The input hash and the `market_totals.csv` reconciliation passed. No modeled person has missing `fpl`, none is 65 or older, and all 30 reproduction guards passed at 1e-9. n_hh = 37,408 (v0.1.10: 37,719). An independent recompute from the person table, outside R, matched A1 and A2 to about 1e-14.

| At 400% annual FPL | Value (full precision) | JK SE |
|---|---|---|
| A1, enhanced stock share 50-64, Marketplace plus off-exchange | 0.361688198963359 | 0.0130444572865026 |
| A2, 50-64 share of net change, Marketplace plus off-exchange | 0.577605917242276 | 0.0220532983645828 |

- Registered-value guard constants for `v02` mode: A1 0.362, A2 0.578.
- `model_side.csv` SHA-256 `72d27805d8479e4c4c763057ca26246b8b163276dc02b291493ea38e58db5808`.
- `model_jk.csv` SHA-256 `09c8cef9b92ee3891befc9a75075594a24c51787b90b33a7892b203172043e70`.
- Supporting values at 400%: current-law stock share 50-64 is 0.314 (of 5.48M); enhanced stock 6.68M; net change 1.20M; Marketplace only A1 0.389, A2 0.515.

**Model-side expectations already missed.** The expectations file put A1 at 0.31 to 0.35, below v0.1.10, and A2 at 0.40 to 0.55. Both model values lie above those ranges, and v0.2 is older than v0.1.10 on both. The expectations file is not changed; the misses will be reported as misses. No ACS value has been computed on v0.2, and the port check has not run.
