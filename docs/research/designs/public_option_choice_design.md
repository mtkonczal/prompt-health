# Public option as a plan people choose: design note

Status: design only, nothing implemented (2026-12-08, branch `po-choice`). Version of record: PROMPT v0.1.10 (`d72`). Owner decisions are marked **OWNER DECISION**; no values are picked here.

Finish-line link: the public option is a parked item in `PROJECT_STATE.md`. This note advances none of the six finish-line items; it prepares a parked item for the owner's ruling.

## 0. What was removed and why the old modules cannot be the base

`25_public_option_struct.R` (Tier 2) multiplies the cost of every on-exchange plan by `m_po` (`po_cost_multiplier`, `24_public_option_rf.R:105-125`, `m_po = 1 - psi (1 - c_po)`), then solves one marketplace pool at that cost (`po_struct_solve_premiums`, `25:185`). No plan is added and nobody chooses it; private insurers are repriced by fiat, and with `psi = 1` the benchmark falls by the full discount. The new model replaces the cost multiplier with a plan that has its own price, its own pool and its own take-up.

## 1. Where the choice set lives (code map)

### Singles (nested logit)
| Item | Location |
|---|---|
| Alternatives, nest, group, tier vectors (`UN MCD ESI mB mS mG oB oS oG`) | `R/03_singles_data.R:24-27` |
| Accessors keyed on a data column (`cm_alts_of(d)`, `cm_nest_of`, `cm_group_of`, `cm_tier_of`, `cm_mu_of`; `par_row` adds `PAR`) | `R/21_nondep_par.R:10-18` |
| Probabilities | `nl_probs` `R/02_nested_logit.R:28`; log-sum `nl_logsum` `R/11_employer_offers.R:65` |
| Premiums, credit, CSR variant, gross at factor 1 (`C`, `gross1` hard-code the nine columns) | `cm_premiums` `R/04_utility.R:32-60` |
| Utility, availability | `cm_base_utility`, `cm_availability` (`R/04_utility.R:151, 159`) |
| Shifters: one delta per group and cell, plus tier `tau` by alternative tier | `cm_shift_matrix` `R/05_calibrate.R:59-71`; calibration targets `mkt_cols <- c("mB","mS","mG")` `05:91`, check at `05:129` |

### Families (generalized nested logit)
| Item | Location |
|---|---|
| `fm_alts` (26 columns), `fm_tier`, `fm_types` | `R/08_family_utility.R:38-43` |
| Member cover codes per alternative (`fm_member_cover`) and typing (`fm_member_type`) | `08:45-62` |
| Premiums, `C` (26 columns), `gross1`, `gross1_elig` | `fm_premiums` `08:115-182` (columns written at `08:152-182`) |
| Availability rules per alternative | `fm_availability` `08:236-250` (SM rows `08:247-248`) |
| Alpha (allocation of each alternative to nests `ESI MKT OFF PUB UN`), pooled shares | `fm_alpha` `08:302-333` (`mB/mS/mG` at `08:321-322`, SM at `08:326-332`) |
| GNL probabilities | `gnl_probs` `R/06_gnl.R:17` |
| Shifters: member counts by type times delta by type and cell, plus tier tau | `fm_apply_shifters` `R/09_family_calibrate.R:135-160`; targets `mkt_cols` `09:215` |
| Observed alternative (forced available) | `fm_observed_alt`, `fm_force_index` `R/10_premium_loop.R:102-107` |

### Every place the marketplace alternative names are listed (grep, non-test code)
`03:24-27`; `05:91,129`; `08:38-41,47,59,101,177-181,228,247-248,321-326`; `09:215`; `10:48,63,122,213,222`; `11:60-61,245`; `13:260-264`; `13b:68`; `14_ptc_full:24,30`; `16_scenario:442,495-503`; `18_ledger:90,97,179,317`; `21_kids_family_alt:20` (`FM_ALTS_K`); `21_nondep_par:10-15`; `22_nondep_par_scenario:62`; `23_age_coverage:17,41`; `26_medicare_buyin:26,367,374,559,584`. A new alternative must be added to each list that means "marketplace" or the PO enrollee silently drops out of enrollment, credits, the ledger or the pool.

### Premium pool, projection, scenario, ledger, offers
| Item | Location |
|---|---|
| One national nongroup pool (MKT + OFF); all premiums are base premium times a factor `phi`; balance `phi = R(phi)/R0` | header `R/10_premium_loop.R:1-24`; `eval_both` `10:109-141` (pool claims over the six `ng` columns at `10:122`) |
| Silver-only CSR loading: factors `c(B = phi, S = phi (1+L)/(1+L0), G = phi)`, inner loop on `L`, outer `uniroot` | `silver_components` `10:211-225`; `solve_premiums_silver` `10:227-258` |
| Benchmark is `bench_own` x `phi_S` per person (singles) and `base21 x rate_elig` (families); no rating-area or county id exists on the person file (grep of `base_file/R` and `choice_model/R` finds none) | `R/03_singles_data.R:40-52` (`person_benchmark`), `04:32-39`, `08:115-122` |
| Real plan prices enter only as state tier ratios | `data_build/exchange_puf_2026.R`: rating-area table keeps `S_min`, `S_2nd`, `S_med`, `n_S` (`:100-106`, output `choice_model/data/exchange_py2026_rating_areas.csv`), but the model reads only the 51-row state file (`tier_ratio`, `10:198-207`; `ratio_Smin` = state mean of `S_min/S_2nd`). PUF covers HealthCare.gov states only; the 21 state-based-marketplace states receive the enrollment-weighted HealthCare.gov average ratios (`exchange_puf_2026.R:131-140`) |
| Projection fast path: 1-homogeneity in dollars; guards fail closed on any `prm` leaf that differs from 2026 and is not whitelisted | `R/13b_projection_fast.R:109-137` (`proj_hom_static_ok`); tests `tests/test_homogeneity.R`, `tests/test_hom_key.R` |
| `score_policy`: allowed scenario fields (`known`, `16:518`), `build_scenario_state` (`16:222`), premium loop (`16:546-548`), offers branch (`16:549-565`), PTC/coverage/ledger (`16:576-588`); 2026 only (`16:527`) | `R/16_scenario.R` |
| Ledger: PTC split by alternative (`ledger_ptcf_s/f` `18:89-120`), Medicaid persons (`18:176-207`), ESI offset (`18:312`), `ledger_compute` `18:426` | `R/18_ledger.R` |
| Employer-offer WTP: log-sum with and without the offer, four family offer states; `eo_alts_offer` lists the SM alternatives; `eval_both_offers` is a second copy of the pool arithmetic over the six `ng` columns | `R/11_employer_offers.R:60-61, 135-178, 244-283`; `eo_f_eval` refuses `mk_family_alt` with drop states (`11:156-160`) |

### Precedents for adding choices without touching the default path
1. **PAR (singles):** extra alternative appears only when a data column exists; every accessor falls back to the old constants (`21_nondep_par.R:10-18`).
2. **mBk and Buy-In (families):** composite variants. Each existing `m*`/`o*` column becomes a log-sum of two variants with scale `lambda`; `fm_alts`, `alpha`, `mu_family`, `beta` untouched (`21_kids_family_alt.R:1-14`; `26_medicare_buyin.R:11-13`).
3. **Buy-In two pools:** `mbi_solve_aca` (inner ACA root), `mbi_outer_solve` (outer secant on the second pool's price, `26:395-470`). This is the closest existing code to a two-pool fixed point.

## 2. Design: the public option as an added plan

### 2.1 Alternatives
Singles: add `pB pS pG` (public bronze, silver, gold) to `cm_alts` via a new data column `po_row` (PAR pattern), group `MKT` (so it inherits the Marketplace cell shifter), tier `B/S/G`, nest per 2.7. Available only where `po_avail` is TRUE on the person row.

Families: two ways (2.8). Recommended on precedent: composite variant on `mB/mS/mG` (and `SM1*/SM2*`, since the family part of an SM alternative is a marketplace plan), so `fm_alts` and the 40-odd sites above stay as they are. The variant is the family on the public plan of the same tier; `pi = P(public | column)` weights pool claims, premiums, credits and enrollment exactly as `fk$Pi` does in `eval_both` (`10:117-131`).

Availability (**OWNER DECISION**, parameter `po_states`): all states; HealthCare.gov states only (the PUF-covered set); an explicit FIPS vector. Mechanism: a person-file column set by an `elig_modifier` passed to `build_scenario_state` (MediKids precedent), never in `cm_params`. Tiers offered (`po_tiers`, subset of B, S, G; silver is required for the benchmark effect).

### 2.2 Public plan premium
Per tier t, per pool unit: `P_po,t = [ pi_rate x util_mult x claims_po,t + T ] / (1 - admin_po) x (1 + CSR load if silver)`.
- `claims_po,t`: claims of the PO's own enrollees, computed as the private plan's claims function (`cm_claims`, `fm_claims`, `10:27-72`) for those enrollees, so adverse selection into the PO is endogenous.
- `pi_rate`: payment ratio of PO to private rates. Reuse `po_cost_multiplier` pieces (`24:105-114`): service weights, `po_*_rate` over `mkt_*_rate`. **OWNER DECISION:** hospital/physician rates as multiples of Medicare (placeholders `rates_125_110`, `rates_100_100`); whether the private comparison rate is held at 1.50 x Medicare.
- `util_mult` (default 1), `admin_po` (default 0.05 in `24:77`; CBO WP 2020-08 note in `24:71-74` says PO admin exceeds FFS): **OWNER DECISION**.
- `T`: risk-adjustment transfer, 2.4.
- Plan design: same tier deductible/OOP max as private (`prm$tier_ded`, `tier_moop`), which keeps 1-homogeneity. Different PO designs (copays, no deductible) are a later switch; they break the fast path.

### 2.3 Private plans and the benchmark
Private premiums come from their own pool: the existing loop (`solve_premiums_silver`) with claims summed over private columns only. PO enrollees leave the private pool, so private claims per enrollee move with selection.

Benchmark with a PO in the silver tier. Let `S_min`, `S_2nd` be the lowest and second-lowest private silver and `S_po` the PO silver.
- Current-law rule (`po_bench_rule = "slcsp"`): benchmark = second lowest of all silver plans = `median(S_po, S_min, S_2nd)`. A PO below `S_min` makes the benchmark `S_min`, not `S_po`.
- Override rule (`"po_if_lower"`): benchmark = `S_po` whenever `S_po < S_2nd`. This is the old Tier 2 `psi = 1` case, now as a rule applied to an actual plan price.
- `"private_only"`: benchmark ignores the PO (diagnostic bound; also the "PO unavailable" limit).

**OWNER DECISION:** which rule. Code consequence: all three are one line each once benchmark is a per-row vector.

Data gap (largest). The model's benchmark is a person-level dollar value, and the person file has no rating area. Exact `S_min`/`S_2nd` per rating area (`exchange_py2026_rating_areas.csv`) cannot be joined. Options (parameter `po_bench_geo`):
- (a) State ratio: `S_min_i = ratio_Smin(state) x bench_own_i`, with `S_2nd_i = bench_own_i` (`ratio_Smin` is already in `exchange_py2026_state_tiers.csv`). No new data, easy, ignores within-state spread (a single price vs a distribution biases the clamp, and `S_min/S_2nd` is near 0.98, so under current law the benchmark effect of the PO is small and mostly operates through the override rule).
- (b) Rating-area join: needs a county or ZIP-to-rating-area crosswalk not downloaded (the PUF has no county detail, noted in `exchange_puf_2026.R:21-25`). Medium effort, new data work.
- State-based-marketplace states (21) are not in the PUF; they get the HealthCare.gov average ratio (`exchange_puf_2026.R:131-140`). The benchmark effect there is imputed, not observed. Flag in any result.
- Also needed: how private insurers respond (do private silver prices fall when a PO enters; `po_private_response`, default none beyond pool selection). The old `psi` is not reused.

### 2.4 Risk-adjustment transfer between the two pools
Parameter `po_ra` in [0, 1]: PO's effective per-enrollee claims = `(1 - po_ra) x own + po_ra x pooled average (private + PO, same tier)`; the private pool receives the offsetting transfer (zero-sum). `po_ra = 0`: separate pools. `po_ra = 1`: community rating across all individual-market plans. Federal subsidy for any shortfall (`po_backstop`, default 0, federal cost line in the ledger). **OWNER DECISION:** value or bracket. Cost: low (a convex combination inside the pool arithmetic), but the zero-sum transfer must be applied in both pools consistently or a test (4.3) fails.

### 2.5 Premium fixed point, two pools
Unknowns: private index `phi_priv`, private silver load `L_priv`, PO index `phi_po` per offered tier, PO silver load `L_po` (if `po_csr_load`). Conditions: private balance (as `10:240-250`), PO balance `P_po,t x (1 - admin_po) = claims_po,t + T`, and the PO CSR load identity. Implementation: a 2-D nested solve in the `mbi_outer_solve` style (outer secant on `phi_po`, inner `solve_premiums_silver` per iterate, `26:395-470`). Failure mode to test: a death spiral in the PO pool (no root); the Buy-In module has a detection routine (unraveling) to copy. **OWNER DECISION:** whether the PO silver carries a CSR load (`po_csr_load`); real plans silver-load because CSRs are unfunded, so default-matching is TRUE, but a federal plan might be funded differently.

### 2.6 Preference shifter for the PO
PO alternative shifter = the same member's Marketplace cell shifter (inherited through group `MKT` / member type `MKT`) + tier `tau` + `po_delta` ($/yr per covered member; the Buy-In precedent `mbi_delta`, `26:12-13`). `po_delta` is not identified: there is no PO enrollment to fit, so it is a bracket, not a fitted parameter (D28 applies to any reported score). **OWNER DECISION:** bracket (Tier 2 used 0, -300, -600 without a stated basis; `25:72` applied it to all marketplace plans, which is the wrong object). Base calibration is untouched because the PO is absent in the base state.

### 2.7 Nesting options (`po_nest`)
- `"mkt_nest"`: PO shares the MKT nest and `mu_MKT`. Singles: set nest name `MKT` in the new vectors; no new `mu`. Families (extra columns): add rows to `fm_alpha`; composite: within-column `lambda`. Easy.
- `"own_nest"`: PO in its own nest with `mu_PO` (not identified; bracket). Singles: add `PO` to `cm_mu_of` (`21_nondep_par.R:20`, as `NDC` = 1 is added today). Families: `fm_alpha` hard-codes five nests (`08:304`) and `mu_family` is in `00_params`; a sixth nest changes every alpha matrix and the GNL. Hard.
- Composite (families only): `lambda` plays the role of `mu_PO`; same non-identification, same `{0.1, 0.5}` style bracket as `mbi_lambda`.

### 2.8 Family implementation choice (`po_family_impl`)
- `"composite"` (recommended): no change to `fm_alts` / `fm_alpha`; family PO shares needed in the pool and ledger via `Pk`-style objects. Medium (about as large as Buy-In `mbi_fam_variant`, `26:244`). Offers not supported initially (`11:156-160`).
- `"columns"`: extend `fm_alts` to 29-32 columns. Touches the 20+ sites above, every `matrix(0, H, length(fm_alts))`, and the fixtures that store dimensioned matrices (risk to the default identity even if extra columns are unavailable, because `fm_alpha` denominators and GNL logsums change shape). Hard.

### 2.9 Employer offers (`11_employer_offers.R`)
The WTP for an offer is a log-sum difference (`eo_wtp`, `11:169-178`); with a PO the no-offer state has a better outside option, so WTP falls and drops rise: this is the main employer-side channel. Singles come for free if the PO is in `cm_alts_of`. Families: `eo_f_eval` and `eval_both_offers` need the PO variant in each of the four offer states, and `eval_both_offers` duplicates the pool sums (`11:244-283`). Phase it last. Phase 1 is households only (`offers$mode = "none"`), as `mk_family_alt` and Buy-In do.

### 2.10 Ledger and federal accounting
PO enrollees' credit = `min(ptc, gross PO tier premium)` (cap rule as `08:129-133`) against the benchmark from 2.3. PO premiums vs claims net to zero federally by construction except `po_backstop` and the RA transfer, both explicit lines. PTC on PO enrollees must be added to `ledger_ptcf_s/f`, `proj_ptc_full` (`14:24,30`), `p2_ptc_own_mkt` (`16:494-514`) and `p2_coverage` (`16:441-478`), where `mk <- c("mB","mS","mG")` is hard-coded. Medicaid and ESI-exclusion lines flow from the new probabilities once enrollment groups include the PO as MKT.
Out of scope unless the owner wants it: cost-shifting of private provider rates when the PO pays less (`po_cost_shift`, default 0); hospital finances.

### 2.11 Projection
`score_policy` is 2026 only (`16:527`). The fast path in `13b` is fail-closed: a PO switch that differs from 2026 would fall back to the slow path (correct but slow); add an explicit guard `po_on` to `proj_hom_static_ok` first, and prove homogeneity (PO claims = ratio x private claims at the same r) before whitelisting. Known latent defect to avoid: `proj_align()` changes only `F$cal$shift` (`PROJECT_STATE.md` item 3); a PO built by delta-based rebuild would drop the family alignment, so any PO code must read `F$cal$shift`, not rebuild from delta.

## 3. Reuse from `25_public_option_struct.R` and `24_public_option_rf.R`

Reusable:
- `24`: `po_params` service-weight / rate structure and `po_cost_multiplier` pieces (provider-rate and admin ratios); validation block.
- `25`: pattern of a standalone scenario layer that evaluates both models, the exact PTC split for the ledger (`po_struct_ptc_split`, adapt to PO columns), `po_struct_mkt_counts` (member counts per HIU, for `po_delta` scaling), `po_struct_run`'s base anchor + two-pass employer structure.
- `26`: `mbi_outer_solve`, `mbi_solve_aca`, unraveling detection; the composite pattern.

Must be new: PO alternatives and availability flag; separate PO pool and RA transfer; benchmark rule and `S_min` handling; two-pool fixed point; PO silver CSR load; PO columns in coverage, ledger, `ledger_ptcf_*`, projection; tests.
Not reused: `m_po` applied to all on-exchange plans (`25:34-45`), `psi` pass-through, the `delta_po` on all marketplace plans (`25:72`), and `fac_off` handling.

## 4. Parameters and switches (every one default OFF; none picked)

All PO settings travel in a `score_policy` scenario field `po` (a list), validated like `po_params`; cm_params gets at most one master `po_on = FALSE` if the base object needs to know (register it in `new_fields`, `tests/test_params.R:40`). With `po` NULL the code path is the old one.

| Parameter | Options | Consequence / effort | |
|---|---|---|---|
| `po_states` | all / HealthCare.gov / FIPS | one modifier column; easy | OWNER DECISION |
| `po_tiers` | subset of B,S,G | availability mask; easy | OWNER DECISION |
| payment rates (`po_hosp_rate`, `po_phys_rate`, ...) | multiples of Medicare | scalar ratio `pi_rate`; easy | OWNER DECISION |
| `util_mult`, `admin_po` | scalars | easy | OWNER DECISION |
| `po_ra` | [0,1] | convex combination in pool; low | OWNER DECISION |
| `po_backstop` | 0 / share | one ledger line; low | OWNER DECISION |
| `po_csr_load` | TRUE/FALSE | second silver-load loop; medium | OWNER DECISION |
| `po_bench_rule` | slcsp / po_if_lower / private_only | per-row vector rule; easy | OWNER DECISION |
| `po_bench_geo` | state ratio / rating-area join | (a) easy, (b) needs crosswalk, medium | OWNER DECISION |
| `po_private_response` | none / rate pass-through | extra scalar on private claims; low | OWNER DECISION |
| `po_delta` | $/yr per member (bracket) | shifter add-on; easy | OWNER DECISION |
| `po_nest` | mkt_nest / own_nest (/ lambda) | singles easy; families own_nest hard | OWNER DECISION |
| `po_family_impl` | composite / columns | medium vs hard | OWNER DECISION (technical, recommend composite) |
| `po_offers` | households only / with offer response | later phase; hard | OWNER DECISION |
| `po_design` | same as private tier / other | other breaks homogeneity | OWNER DECISION |
| `po_cost_shift` | 0 / scalar | extra private claims term; low | OWNER DECISION |

## 5. Implementation plan

Rule throughout: default OFF is bit-identical; no change to `base_file/R/06_taxes_eligibility.R`, `tests/reference/`, `tests/fixtures/`.

1. **Spec and pre-registration (0.5 day).** Owner rulings on section 4. Commit `*_decisions.md` and `*_expectations.md` in `docs/research/preregistrations/` (D28) before any reported score; mechanism, not direction.
2. **Singles alternatives (1-2 days).** `po_row` column, `pB/pS/pG` in the `cm_*_of` accessors, `cm_premiums` / `cm_availability` / `cm_shift_matrix` extensions, `cm_enrollment`. Tests: (i) with `po` NULL, singles probabilities IDENTICAL to base (`ident_d72`, `projid_d72`); (ii) with PO available but priced at +Inf (or `po_avail` all FALSE), probabilities equal the no-PO run to 1e-12; (iii) probabilities sum to 1.
3. **PO pool and benchmark, singles only (2 days).** PO premium, `po_bench_rule`, `po_ra`, 2-D fixed point (reuse `mbi_outer_solve`). Tests: PO pool balance residual < tol; `po_ra = 1` makes PO and private average cost per tier equal; `private_only` rule reproduces the no-PO benchmark; PO priced infinitely high leaves private equilibrium unchanged; unraveling flag fires on a synthetic adverse system.
4. **Family composite variant (3-4 days).** `po_family_impl = "composite"` through `eval_both` / `silver_components` / enrollment, `Pk`-style weights. Tests: composite with `pi = 0` equals M-variant exactly (mBk test pattern, `test_p5_mbk.R`); lambda to 0 limit; household-sum identity (persons) holds.
5. **Ledger, coverage, PTC (1-2 days).** Add PO columns to `ledger_ptcf_*`, `proj_ptc_full`, `p2_ptc_own_mkt`, `p2_coverage`, `p2_family_groups`. Tests: with PO unavailable, `ledger_compute` output IDENTICAL to no-PO; PTC replication equals `ledger_ptc_split()` (Buy-In test pattern); coverage identity (persons sum).
6. **`score_policy` wiring (1 day).** Add `po` to `known` (`16:518`); refuse unsupported combinations (offers, projection years, `mk_family_alt`) with clear errors; unit test the refusals.
7. **Projection guard (0.5 day).** `po_on` in `proj_hom_static_ok` (fail closed) plus a `test_homogeneity.R` case; whitelist only after a numeric proof.
8. **Employer offers (3-5 days, optional, last).** PO variants in the four offer states and WTP; extends `eval_both_offers`. Test: offers ON, PO unavailable, equals existing offer run.
9. **Retire `24`/`25` (0.5 day).** After step 3 reproduces the old Tier 2 numbers only if the owner wants a bridge; otherwise delete.
10. **Results and gates (1 day).** New `choice_model/tests/test_public_option_choice.R`; append it to the test loop in `choice_model/ops/run_gates.sh:42`; add new `cm_params` fields (if any) to `new_fields`. Run `GATE_SCOPE=current` per step, full suite before any re-baseline.

Rough total: 2.5 to 3.5 weeks of focused work for households-only; 4 to 5 with employer offers.

## 6. Biggest risks

1. **Benchmark geography.** No rating-area id on persons; 21 SBM states imputed. Under the current-law rule the PO may barely move the benchmark; the headline federal effect then depends on the override rule and on data we do not have. Mitigation: report both rules, state the imputation.
2. **`po_delta` and `mu_PO`/`lambda` are not identified.** Take-up and therefore pool composition are driven by assumed values; only brackets are honest. D28 forbids tuning them to an outside score.
3. **Adverse selection in the PO pool.** The fixed point may have no root; need unraveling detection and a stated treatment.
4. **Bit-identity.** Widening global `fm_alts` is the quiet way to break `ident_d72`; the composite route avoids it.
5. **Silent omission.** Any list of marketplace alternatives not updated (section 1 grep) drops PO enrollees from credits, enrollment or the ledger; tests 5 above are the guard.
6. **Offers and projection** are the two places the code already refuses combined features (`11:156-160`, `16:527`); do not promise them in phase 1.
7. **Private-side response** (provider cost shifting, insurer repricing) is outside the model unless `po_cost_shift` / `po_private_response` are turned on; omission biases federal savings upward relative to the old Tier 2 reprice, which assumed the entire marketplace gets the discount.
