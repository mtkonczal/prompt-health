# D34 Task 1: where each enhanced-PTC term is computed (Programmer scoping)

2026-12-07. Read-only. One short R inspection was run (script
`/private/tmp/claude-501/-Users-mtkonczal-Documents-GitHub-prompt-health/9f037604-2314-4b96-8abe-21a0f696b154/scratchpad/inspect.R`).
It read `results/aca_ptc_reconciliation/cells.csv` and the v4 person file and called only
`person_benchmark()`. No scenario was scored and no repo file was edited apart from this note.

## 1. Credit map under `d72` (v4, enhanced schedule, `offers = perm`)

Credit for every unit, offer state and marketplace tier `t`:
`credit_t = min( max(B - RC, 0), G_t )`, where `B` is the benchmark, `RC` the required contribution and `G_t` the gross premium of tier `t` for credit-eligible members.

| Term | Singles (`hiu_size == 1`) | Families (`hiu_size >= 2`) |
|---|---|---|
| Age curve | `aca_age_curve()` `choice_model/R/01_plan_design.R:88-100`: federal default curve, 0-14 = 0.765, 21 = 1.000, 64 = 3.000 (3:1), applied in every state | same, `ac` set in `person_benchmark()` `03_singles_data.R:44` |
| Base premium (age 21) | `person_benchmark()` `03_singles_data.R:42-59`: `base21` = state weighted median of `pe_slcsp_tu / ac` over one-person tax units with `pe_slcsp_tu > 0` (`:45-46`) | `hiu$base21` = the first head's state `base21` (`07_family_data.R:62-64`); no rating-area variation |
| Own benchmark | `bench_own = pe_slcsp_tu` (PolicyEngine, rating area, PY2026, `base_file/policyengine/run_pe.py:241`) for one-person tax units, else `base21 * ac` (`03_singles_data.R:49-51`) | `B = base21 * fv_S * rate_elig` (`08_family_utility.R:122`) |
| Family members in the benchmark | n/a | `rate_w = ac`, zero for children under 21 ranked 4th or older (`07_family_data.R:52-55`, 45 CFR 147.102(c)(3)(iii)); `rate_elig = sum(rate_w * ptc_elig_m)` (`07_family_data.R:181`); SMk split arrangements use `rate_elig_x{k}`, the eligible members excluding the worker (`:186-189`; credit `08_family_utility.R:157-158`, `14_ptc_full.R:38-40`) |
| 2026 premium level | PolicyEngine `aca_ptc_slcsp` for coverage year 2026; `prem_scale = 1` (`00_params.R:487`); premium-loop factor `fv[["S"]]` scales the benchmark under each schedule (`04_utility.R:36-38`) | same, `08_family_utility.R:117-122` |
| Tier prices | `tier_ratio()` state B/S/G ratios from `exchange_py2026_state_tiers.csv` (`10_premium_loop.R:198-207`, `00_params.R:695-705`); S = 1, so the silver price equals the benchmark | same |
| Applicable % | `applicable_pct()` `01_plan_design.R:104-110`, linear interpolation; schedules `00_params.R:741-756`. Enhanced: 0/0/2/4/6/8.5 at 0/150/200/250/300/400, flat 8.5 above 400 (`rule = 2`), `max_fpl = Inf` | same |
| Income | `project_ptc_income()` `03_singles_data.R:69-82`. v4: `fpl_proj = fpl_proj_mkt` (CMS-mapped) for baseline marketplace enrollees, else annual `pe_aca_magi_fpl_pct`; `magi_proj = fpl_proj/100 * poverty_line_2025()` when mapped, else `pe_aca_magi_2026`. Fixed across scenarios. Incomes are CY2025 dollars, not uprated (`base_file/R/06_taxes_eligibility.R:18-24`, read only) | same function on the HIU (`07_family_data.R:89-97`); income is the first head's tax unit (`:62-63`) |
| Poverty line | `poverty_line_2025()` `00_params.R:729-735`: 15,650 + 5,500/person (AK, HI separate) | same |
| Required contribution | `RC = ap/100 * magi_proj * bench_share` (`01_plan_design.R:116-121`); `bench_share` = own benchmark / sum of under-65 tax-unit members' benchmarks (`03_singles_data.R:53-58`) | `RC = ap/100 * magi_proj * 1` (`08_family_utility.R:122`) |
| ESI firewall | `affordable_esi`: offer and `esi_ee_contrib_single` (1,530) <= 9.96% of `magi_proj` (`03_singles_data.R:138`, `00_params.R:179, 208`); offer-dropped state sets `affordable_esi = FALSE` | `fm_ptc_eligibility()` `07_family_data.R:154-191`: family test on `esi_ee_contrib_family` (7,260), worker on self-only (post-2023 fix, `family_glitch = "0"`, `00_params.R:416`) |
| Medicaid/CHIP and other bars | `cm_single_ptc_base_elig()` `03_singles_data.R:91-98`: lawful, not Medicaid/CHIP-eligible on rules, `fpl_proj >= 100`, no affordable offer, or a v4 "reporter"; `mcd_credit_bar` also bars `medicaid_chip_elig_hisim` | `pub` members off the plan (`07_family_data.R:44, 56`); `ptc_elig_m` (`:178-180`) |
| Income test | `elig & fpl_proj <= max_fpl` (`04_utility.R:37`) | `08_family_utility.R:121` |
| Cap at chosen plan | `pmin(ptc, gross_t)`: `14_ptc_full.R:25` (outlay), `18_ledger.R:91`, accounting `aca_ptc_accounting.R:9` | `pmin(ptc, gross_elig_t)` (eligible members' premium only, 36B(b)(2)(A)): `08_family_utility.R:131-132`, `14_ptc_full.R:36, 40`, `18_ledger.R:103, 108` |
| Offer states | `proj_ptc_full()` mixes undropped and dropped states with `dv` (`14_ptc_full.R:52-67`); `eo_s_eval`/`eo_f_eval` rebuild premiums per state (`11_employer_offers.R:135-160`) | 4 states (none, 1, 2, both dropped) |

## 2. What is already saved

- `results/aca_ptc_reconciliation/cells.csv`: by income band (annual and projected definitions) x baseline offer x offer state x observed baseline alternative x coverage type (`single_mkt`, `family_mkt`, `split_esi_mkt`). Each row has base and scenario credit $, the probability and credit terms, and base and scenario marketplace people.
- `entrants.csv`, `entrants_cbo.csv`: positive marketplace gain and proportionally allocated credit by band (5 CBO bands). `by_income.csv`, `cbo_comparison.csv`, `totals.csv`, `ptc_reconciliation.csv`, `manifest.csv` (md5 of inputs).
- **Not saved anywhere for `d72`:** benchmark, RC, applicable %, members, ages, state, family size, kid cap, `bench_share`, cap binding, or anything per person or per unit. `choice_model/output/step2b_extract_*.rds` are old-spec (`s14`, Step 2b arms) and not usable here. A trace requires rerunning the d72 enhanced score.

From `cells.csv` (projected income, $B of the gross change), the >= 400% gain of $13.87B splits as follows: families without a baseline offer $7.67B, singles without one $3.09B, families losing an offer $2.45B, singles losing an offer $0.66B, split ESI + marketplace about $0. Families make up about 73% of the dollars and about 70% of the people gain (1.76M of 2.51M). Offer-loss entrants account for $3.11B (22%).

## 3. Proposed trace script (not written or run yet)

`choice_model/analysis/trace_aca_ptc_terms.R`. This is analysis only: no change to `R/`, no new `cm_params` field and no effect on the OFF path.

- **Inputs:** v4 person file (SHA as in the memo), `cm_params("d72")`, both schedules and `offers = list(mode = "perm")`, the same calls as `run_aca_ptc_reconciliation.R`.
- **Reproduction guard:** stop unless dPTC = 48.5505 (tolerance 1e-6) and `entrants_cbo.csv` (2.5114M, $13.098B at >= 400%) reproduce.
- **Per unit x offer state x alternative (mB/mS/mG, SM1*, SM2*), base and scenario:** `base21`, `fv_S`, `rate_elig`, `n_elig`, member ages, kids zeroed by the cap, benchmark source (PE rating area or imputed), state, `B`, `fpl`, `fpl_proj`, income source, `magi_proj`, `ap`, `bench_share`, `tax_unit_size`, `RC`, `M = max(B - RC, 0)`, `G_t`, credit, and `p0`/`p1` (joint with offer-state weights). Use the same entrant weight as the accounting: `share_i * w * p1`.
- **Identity per cell:** `credit = B - RC + floor - capcut`, where `floor = max(RC - B, 0)` and `capcut = max(M - G_t, 0)`. `B` per person = `base21 * fv_S` x (mean age factor) x (eligible-member share). Each table must sum to $5,215 (>= 400%) and $6,994 (< 400%) to rounding.
- **Cuts:** the 5 CBO bands plus < 400% sub-bands (100-150, 150-200, 200-250, 250-300, 300-400); single, family and split; offer loss or not; head-age bands; family size and number of kids; NY/VT and state-curve states versus the rest; singles with `bench_share < 1`. Also enrollment response versus mean credit below 400%.
- **Outputs:** `results/aca_ptc_reconciliation/trace/{band_identity,band_by_structure,age_benchmark_dist,cap_floor}.csv` (aggregates only). Write a unit-level `.rds` to `choice_model/output/` (gitignored) for follow-up queries.
- **Runtime:** one calibration plus one perm score plus a vectorized trace. This was not measured. My estimate is 15-30 min, single thread, under 4 GB.
- Static "statutory-fix" recomputations at fixed probabilities (section 4) need preregistration first because they change empirical meaning. Keep them out of the first run.

## 4. Possible statutory and specification problems, ranked by likely effect on the >= 400% overshoot

1. **Single HIUs in multi-person tax units get only a benchmark share of the contribution (likely to overstate the credit).** `bench_share < 1` (`03_singles_data.R:53-58`) divides the tax unit's RC across all under-65 members, whether or not they enroll. Under 36B, the full `ap x household income` is netted against the benchmark of the members who actually enroll. Example: a dependent aged 23 at 500% FPL enrolling alone, with the parents on ESI, has a statutory credit of about 0. The model gives roughly the benchmark minus 18% of RC. The enhanced 8.5% cap with no income limit is what lets this produce dollars above 400%. Inspection (weighted, v4): 19.35M under-65 single-HIU people have `bench_share < 1`, and 6.3M of them have annual FPL > 400. Their ages are 11.3M at 19-25 and 7.9M at 35-64. Families instead use share = 1 even when a member of their tax unit is modeled as a separate single, so in that case the total RC is counted 1 + s times. The direction is mixed overall, but should be net overstating for entrants whose relatives are not on the marketplace. **Top candidate for the trace.**
2. **Community rating and state age curves are ignored outside one-person PE units.** PE's SLCSP is flat by age in NY ($8,160 in all age bands) and VT ($15,588). The model backs `base21` out with the federal curve and then reapplies 3:1 to families and imputed singles. That overstates benchmarks for older NY/VT families and understates them for younger ones. DC, MA, MN, MS, OR and UT use their own curves (list to verify against CMS's state age-curve table). NY and VT also price families with tier multipliers instead of summing members.
3. **Incomes are not uprated to 2026 while premiums are PY2026.** `pe_aca_magi_2026` is in CY2025 dollars. For non-enrollee entrants, `fpl_proj = fpl` against the 2025 guideline gives the right FPL ratio, but RC in dollars is about one year's income growth too low against 2026 premiums. That overstates the credit by about `g x RC` (about $500 for a family at 450% if g is about 4%). The same holds under current law, but there the >= 400% RC never applies.
4. **Family benchmarks use the state median `base21`, not the rating area.** This is unbiased only if the within-state distribution is symmetric. Premiums are right-skewed, so this probably understates. It goes in the opposite direction and is second-order for the mean.
5. **Level check.** Population-weighted age-40 benchmark = $8,063/yr ($672/mo). KFF's 2026 average benchmark for age 40 is about $625/mo by my recollection, **not verified**. Different weighting (CPS population versus enrollment) could explain part of a gap of about 7%. Verify against the KFF and CMS PY2026 landscape before drawing a conclusion.

**Checked and correct as coded:** the enhanced schedule (0/2/4/6/8.5, 8.5% above 400%, no income cap); current-law 2026 schedule (2.10, 3.14-4.19, 4.19-6.60, 6.60-8.44, 8.44-9.96, 9.96, 400% cliff; Rev. Proc. 2025-25); federal default age curve and 3:1 at 64; the 3-child cap under 21; the family benchmark as a sum of members' age-rated premiums (outside NY/VT); the cap at the chosen plan's premium, with family caps on eligible members only; the post-2023 family-glitch firewall; 2025 poverty guidelines for PY2026.

**Minor:** the firewall uses a national flat employee contribution (`d72`, not `p4`); kid-cap ranking ignores lawful status; the 9.96% affordability threshold is kept under the extension (I believe this is correct, since its indexing is separate from the ARPA applicable-percentage override, but I have not verified it).
