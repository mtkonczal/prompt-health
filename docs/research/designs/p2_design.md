# NewPath Phase 2: decoupling scenario state from the base calibration (DESIGN, no model code yet)

Branch `p2-scenario` (from `main` 174f5fc). Written 2026-11-28 after reading NewPath section 4, the panel and memo catches, and `R/03, 04, 05, 07, 08, 09, 10, 11, 14`. Line numbers refer to `main` at 174f5fc. Nothing here has been run; every runtime and memory figure is an estimate from earlier logs or arithmetic and is marked as such. Items that change empirical meaning are marked **[EM]**. Section 3 is a decision for the reviewer and the owner, not made here.

## 0. Summary of the problem and two findings beyond the panel's

The panel's catch is right: `mem$pub` is set once from `medicaid_chip_elig_hisim` (`07_family_data.R:34`) and flows into the family moments, claims, type counts and the pre-multiplied shifter matrix. Two further places make the problem worse than "stale flags":

1. **Observed-alternative forcing silently restores Medicaid.** `cm_availability()` forces every unit's observed base-year group available (`04_utility.R:166-172`, `A[i, keep] <- TRUE` where `d$obs == g` and no column of group g is available). `eval_both()` and `eo_f_eval()` force each HIU's observed alternative `F$oa$idx` available (`10_premium_loop.R:103`, `11_employer_offers.R:136`). A single observed on Medicaid who loses `elig_mcd`, or a family observed on `PUB`/`EPO*`, therefore keeps Medicaid in the choice set even after the eligibility flag is flipped. Any scenario state must redo the forcing with scenario eligibility (reachability ignoring the budget, as `fm_observed_alt()` does at calibration, `09_family_calibrate.R:28-40`), or flipping the flag is a no-op for the people most affected.
2. **The offer-state variants inherit the base flags.** `eo_family_variant()` (`11_employer_offers.R:106-112`) copies `F$fam` and reruns only `fm_ptc_eligibility()`; `pub`, `on_plan`, `n_on`, `rate_on` are inherited from the base. `eo_setup()` must be rebuilt from the scenario state, not from the base.

## 1. Where base-year eligibility is baked in, and what to rebuild

Eligibility inputs on the person file: `medicaid_chip_elig_hisim` (the model flag, rules OR reports), `medicaid_chip_elig_rules` (rules only), `lawful_present`, `pe_medicaid_category` (disability categories drive held-constant), plus, for Switch B, a new `ptc_barred` column (see section 5). A scenario's `elig_modifier(p)` returns a modified person table; it must set `_hisim` and `_rules` consistently (the singles credit rule reads both, `03:118`).

### 1a. Families (`build_families`, `07_family_data.R`)

| Where | What is baked | Rebuild when `pub` or `lawful` changes? |
|---|---|---|
| 07:34 | `mem$pub` from `medicaid_chip_elig_hisim`; `mem$lawful` | yes (the source) |
| 07:41-43 | `kid_rank`, `rate_w`: age rating counts only the three oldest non-public children under 21, so `rate_w` changes when a child's `pub` flips | yes |
| 07:44 | `on_plan = lawful & !pub`, `off_plan = !pub` | yes |
| 07:47-53 | HIU: `n_pub`, `n_on`, `n_off`, `rate_on`, `rate_off`, `any_pub_rules_only` | yes |
| 07:73-74 | `pub_not_o1/o2/o12`, `has_pubkid` (availability of SPO*, ECD*) | yes |
| 07:96 | `split_ok = n_pub > 0 & n_pub < n_mod` (availability of EPO*, ECD*) | yes |
| 07:97-104 | `obs`, `obs_type` (observed choice; uses `on_plan`, `split_ok`) | **no, keep base**: the observation is data; used only for calibration and, below, for forcing |
| 07:88-93 -> `fm_ptc_eligibility` (07:~127-169) | `ptc_elig_m` (needs `on_plan`), `n_ptc_elig`, `rate_elig`, `ptc_base_elig`, `elig_x1/x2`, `rate_elig_x*`, `rate_on_x*`, `n_on_x*` | yes (it is a function of the above plus offers; already callable on a copy) |
| 07:99-123 | `fpl_proj`, `magi_proj` (`project_ptc_income`), `fpl_cell`, `fpl_band`, `age_band` | no (income, not eligibility), unless the scenario changes income **[EM, out of scope for Phase 2]** |
| 07:108-125 | `Sp`, the member x draw spending matrix (seeded; depends only on `mem` rows and `family_seed`) | **no, reuse** (identical if `mem$pid` order is identical; assert) |
| 08:45-60 `fm_member_cover()` | member cover codes from `pub`, `lawful`, `is_o1/is_o2`, `A_AGE` | pure function of `mem`; recompute from scenario `mem` |
| 08:95-109 `fm_all_moments()` | E and Var of HIU OOP for 32 plan/option keys, via `fm_member_cover` | yes, but **row-wise**: an HIU's moments depend only on its own members |
| 08:244-255 `fm_type_counts()` | `tc$N[[t]]`, `tc$W[[t]]` (H x J): members by coverage type per alternative | yes, row-wise |
| 10:45-56 `fm_claims_all()` | claims per plan key from `fm_member_cover` (`mB`, `oB`, `SMk`) | yes, row-wise |
| 08:214-240 `fm_availability()` | reads `n_pub`, `split_ok`, `has_pubkid`, `pub_not_*`, `n_on`, `n_off`, `n_on_x*`, `offer*` | recomputed per call from scenario `hiu` (no state of its own) |
| 08:262-295 `fm_alpha()` | GNL nest allocation shares: member shares by cover type, pooled over HIUs where the alternative is available | see 3b **[EM]** |
| 09:89-95 (inside `shift()`) `F$cal$shift` | `sum_t N_t(alt) * delta_t[cell_t] + seg + tau`, an H x J matrix **frozen at calibration** and added in `eval_both` (10:105) and `eo_f_eval` (11:142) | yes: recompute from `tc_scen$N` with base `delta`, `cells`, `tau`, segment terms |
| 10:103, 11:136 | forcing of `F$oa$idx` available | yes (finding 1) |
| 10:104, 11:139 | O4 off-exchange dominance uses `fp$ptc > 0 & n_on == n_off` | no state; follows scenario `hiu` |
| 09:28-40 `fm_observed_alt()`, `F$oa` | observed alternative index per HIU (best match of observed member types, searched over base eligibility) | reuse `idx` for calibration targets only; forcing in scenarios uses a scenario-reachability test |
| 09:58-64 `fm_glitch_exposed()` and the segment term | exposed-HIU flag from `fm_ptc_eligibility` under two glitch rules | reuse base flag (it is a calibration segment label) unless the scenario changes eligibility of exposed HIUs **[EM, 3c]** |
| 14_ptc_full.R `ptcf_*` | reads `F$fam$hiu` (`elig_x*`, `rate_elig_x*`), `V0` | follows scenario `fam`, `V0` |

Held-constant members (age 65+, Medicare, military, outside ESI, disability Medicaid, adults with both ESI and Medicaid; `fm_member_held_constant`, 07:21-25; singles 03:92-95) are outside S and F in every scenario. A Medicaid-loss scenario therefore does not move them. The adults with both ESI and Medicaid are a quiet leak in a Medicaid-loss test (they lose Medicaid but keep ESI, so coverage is unchanged, which is probably right); the reporting layer should state the number of held-constant Medicaid persons next to the results (`proj_held()` already tracks them).

### 1b. Singles (`build_singles`, `03_singles_data.R`)

| Where | What is baked | Rebuild? |
|---|---|---|
| 03:106 | `elig_mcd = medicaid_chip_elig_hisim` | yes |
| 03:107 | `elig_mkt = lawful_present` | yes (only for immigrant-status scenarios) |
| 03:118, 124 | `ptc_base_elig` from `lawful`, `medicaid_chip_elig_rules`, `fpl_proj >= 100`, firewall, reporter, and the M4 bar (`!elig_mcd`) | yes |
| 11:101-102 | `eo_singles_no_offer` repeats the same rule | rebuilt through `eo_setup` |
| 03:128-145 | `obs` and the O4 relabel (`ptc_cl > 0`) | no, base (calibration only) |
| 04:157-158 | `cm_availability()`: MCD column = `d$elig_mcd`; MKT = `elig_mkt` | follows scenario `d` |
| 04:166-172 | forcing of the observed group | yes (finding 1): force only if the group is reachable in the scenario |
| 05:21-37 | `cm_cell_map()`: every person keeps a cell key **even where the group is unavailable in the base year** (05:31-33, a documented 2026-11-25 fix) | **reuse base keys** (precedent for option A in section 3) |
| 04 `cm_oop_moments`, `S$mom`, `sg$P`, `sg$S` | spending and OOP by plan; independent of eligibility | **reuse entirely** |
| `cm_claims()`, `bench_own`, `bench_share`, `income`, `esi_cost_post` | independent of Medicaid eligibility | reuse |

So for singles, scenario state = a copy of `d` with `elig_mcd`, `elig_mkt`, `ptc_base_elig` (and `ptc_barred`) replaced, everything else shared. Singles are cheap.

### 1c. Rebuild vs reuse, in one table

| Object | Decision |
|---|---|
| `fam$Sp`, `S$mom`, `sg$P/S`, `plans`, base `delta`, `tau`, `cells`, `alpha` (default), `R0`, `b0`, holders, base evaluation | reuse (immutable `base_cal`) |
| `fam$mem`, `fam$hiu` eligibility-dependent columns (1a) | rebuild (row-wise for changed HIUs) |
| `F$mom`, `F$ca`, `F$tc`, `F$cal$shift` | recompute only the rows of changed HIUs; copy the rest from base |
| `eo_setup()` variants `d0, f01, f10, f00` | rebuild from scenario state (they are scenario-dependent) |
| availability forcing | recompute with scenario reachability |
| premium objects (`fm_premiums`, `cm_premiums`) | not state; recomputed per evaluation as now |

"Changed HIU" = any member's `pub`, `lawful` (or `ptc_barred`) differs from base. Dependence is row-wise because every family object is a per-HIU sum over that HIU's members, so rows of unchanged HIUs are bit-identical to base by construction.

## 2. The immutable `base_cal` object

`calibrate_baseline(p_base, prm, sched_base, plans)` runs today's `setup_singles()` + `setup_families()` + base `eval_both()` and returns a frozen list (a list with a `class` and a config fingerprint; never modified downstream):

```
base_cal
  $prm            the cm_params() object (and the config path / preset, for the record)
  $sched_base     current-law schedule used for calibration
  $plans          build_plan_designs() table
  $p_base         person file used (kept so the modifier can be applied and diffed)
  $S              singles base state: sg (P, S, d), mom, A0, prem0
     $S$cal       delta[MCD, ESI, MKT, OFF]: named numeric by cell key ("f_lt100|a_le30", "f_100_138", "all", ...)
                  tau[B, S, G]; cells[group]: per-person cell key (length n); targets; iterations
  $F              families base state: fam (mem, hiu, Sp), mom, tc (N, W), ca, A0, prem0
     $F$oa        idx (observed alternative per HIU), matched_share, forced, A
     $F$alpha     J x 5 GNL allocation (ESI, MKT, OFF, PUB, UN)
     $F$cal       delta[ESI, MCD, MKT, OFF]: named numeric by cell key; tau[B, S, G];
                  cells[type]: per-HIU cell key (length H); targets; iterations;
                  segment = list(d = dseg[type], exposed = logical H, targets) when fam_segment;
                  shift: the H x J base matrix (kept only for the identity test, not used by scenarios)
  $base_eval      eval_both(S, F, prm, sched_base, 1): sP, fP, s_enr, f_enr, R, claims, prem1
  $R0             base_eval$R
  $b0             silver_components(S, F, base_eval): list(Rstd, L)
  $holders        eo_holders(p, S, F, prm): offer holders keyed to S$d rows and F$fam$hiu rows (row order must be preserved by scenarios; asserted via pid / hiu_id)
  $phi_base       c(B = 1, S = 1, G = 1)
```

Not in `base_cal`: `V0 = eo_setup()` (scenario dependent), the `probs` closure (rebuilt from `alpha`, `mu_family`, `beta`; closures do not serialize).

**How shifters are re-applied.** Families (09:89-95 in `shift()`): for scenario state with type counts `tc_scen`,

```
shift_scen[h, a] = sum_t tc_scen$N[[t]][h, a] * delta_t[ cells_t[h] ]          t in ESI, MCD, MKT, OFF  (UN = 0)
                 + (fam_segment) sum_{t in seg types} tc_scen$N[[t]][h, a] * dseg[t] * exposed[h]
                 + tau[tier(a)]  for the marketplace and outside alternatives
```

with `delta`, `cells`, `tau`, `dseg`, `exposed` taken from `base_cal` (section 3 asks whether `cells` stays base-fixed). This is the same expression as `shift()`, evaluated on `tc_scen`; for unchanged rows it equals the base matrix bit for bit (same operands, same order). It must be a new function `fm_apply_shifters(tc, cal, fam, prm)` that `shift()` itself calls, so calibration and scenario use one code path.

Singles: `cm_shift_matrix(d, cells, delta, tau)` (05:39-50) already depends only on base cell keys and group deltas, so `S$cal` is reused unchanged: a person's MKT/OFF/ESI columns carry `delta_g[cells[[g]][i]]` whatever their eligibility, and the MCD column becomes unavailable via `A`. Singles' shifters are per alternative group, not per member, so there is no per-member count to recompute.

## 3. The empirical-meaning question **[EM]** (not decided)

When a member loses Medicaid, their cover code under marketplace alternatives changes from `M` (type MCD, shifter `delta_MCD[cell]`) to `F` (type MKT, shifter `delta_MKT[cell]`, if lawfully present) or to `U` (type UN, 0, the normalization). Under the plain carry-over the member's MKT shifter is the one calibrated on observed marketplace enrollees in their HIU's cell. Those enrollees were never Medicaid-eligible, so their MKT shifter is identified from a different population than the displaced members. Nothing in the base data can identify what a displaced Medicaid member's marketplace taste is: the base has no one who was on Medicaid and is now facing the marketplace choice. Every option below is an imputation. (`09_family_calibrate.R:9-11` notes that CBO's member types are finer, "Medicaid prior/new eligibility, CHIP, nondependent children"; the released CBO code and spec do not give the shifter values, so I cannot say what CBO imputes. I have not checked the spec for the Medicaid-type shifter treatment.)

Mechanical facts that hold under every option:
- The UN shifter is 0, so displaced members who end up uninsured carry no taste term; the Medicaid-loss uninsured share is therefore set by (i) removal of the MCD alternative, (ii) credit eligibility and net premiums, (iii) `delta_MKT`, `delta_ESI` of the cell, (iv) `beta`.
- Cells are HIU-level (head age band x `fpl_band`, pooled by observed counts, 09:42-52), not member-level. Eligibility change alone does not move an HIU between cells; only an income change would.
- In `f_lt100` and `f_100_138`, observed MKT counts come disproportionately from CMS-income-mapped enrollees (03:73-77, 152), so `delta_MKT` there may be a strong function of that mapping. I have not looked at the calibrated values; the first step of Phase 3 should print them.

### Option A: base-cell carry-over (also the precedent for singles, 05:31-33)
Use `delta_t[cells_t[h]]` from the base for every type, with the base cell keys. Displaced members take their HIU's base MKT/ESI shifter.
- Pros: no new assumption beyond the existing cell structure; identical code path to calibration; bit-identical when nothing changes; matches how singles already work for groups newly made available.
- Cons: the MKT shifter in these cells is identified from different people (see above); the direction of the bias is not known a priori; for cells pooled to `f_100_138` or `all` the shifter reflects a wider population than the displaced group; MCD shifter simply disappears, so a large positive Medicaid taste term is removed with no compensating term.

### Option B: scenario-cell reassignment (donor cell)
Recompute each affected HIU's cell key in the scenario using the same pooling rule, but with an eligibility-aware income band: members who lose Medicaid are assigned the MKT/ESI shifters of the nearest income band at which the base has enough never-Medicaid-eligible marketplace choosers (for example 138-250% FPL for expansion-repeal losers). Needs a stored pooling table (the counts that decided each cell key) in `base_cal`.
- Pros: the shifter comes from people who actually faced the marketplace-versus-uninsured choice at a nearby income; makes the imputation explicit and auditable (a named donor band).
- Cons: ad hoc: the donor band is a judgment, and the income mismatch (a 100% FPL household using a 140-250% FPL taste) may be larger than the bias it removes; discontinuity at band edges; moves with the cell definitions; not bit-identical to A when anything changes, though identical when nothing changes.

### Option C: neutral shifter for displaced members
Set the displaced members' type shifter to 0 (their `delta_MKT = delta_ESI = 0`, only `tau` remains), equivalent to "their marketplace taste equals their uninsured taste".
- Pros: no borrowed identification; a clean bound; trivially explained.
- Cons: probably too low if marketplace enrollment carries a positive taste in the base (the calibrated deltas make observed enrollment fit); mixes members with and without shifters inside one HIU alternative.

### Option D: separate calibrated shifters by Medicaid-eligibility status (CBO-like finer types)
Add an eligibility-status dimension to the type MKT (never-eligible versus eligible-in-base) and calibrate both.
- Pros: closest to the structure the code comment attributes to CBO.
- Cons: not identified: no base-year person is both Medicaid-eligible and observed on the marketplace in the relevant sense (the M4 bar and `on_plan = lawful & !pub` remove them by construction), so the displaced-member shifter must still be imputed; changes base-year calibration (would need a switch, off by default, to keep Session 14 identity). Adds machinery without adding identification.

### 3b. Related choice: GNL allocation `alpha` **[EM]**
`alpha` (08:262-295) is the nest membership of each alternative, estimated as shares of member cover types across HIUs where the alternative is available. If recomputed from the scenario `mem`/`A`, substitution patterns change with the policy (a policy-dependent "structural" parameter). Default proposal: keep base `alpha` (preferences fixed), offer a sensitivity switch that recomputes it. Needs a decision.

### 3c. Related choice: segment term and observed-alternative index **[EM]**
`dseg * exposed` (family-glitch segment, only when `fam_segment`) and `oa$idx` are base-year calibration objects. Default proposal: keep both from base. The segment flag could differ in scenarios that change eligibility of exposed HIUs; flag, do not recompute.

### 3d. Medicaid gains (expansions, universal child coverage)
Newly eligible members' `pub` becomes TRUE; their type is MCD under `M` covers, shifter `delta_MCD[cell]` from the base cell. `delta_MCD` in the cell is calibrated on observed Medicaid among the eligible; for newly eligible children at 200-600% FPL it is extrapolated from low-income cells (NewPath section 7, Module B already requires bracketing). Same options apply in mirror image; no separate decision, but the reporting must say which option was used.

**Not decided here.** Suggestion on process only: implement a `shifter_rule` switch with A as the reference path (it is the only one that is bit-identical in the no-change case and has precedent in singles), add B and C as sensitivity rules, and report the A-B-C range for any Medicaid-loss number. The reviewer and the owner pick which of these is the headline.

## 4. Fast path for pure PTC schedule shocks (bit-identical)

`score_policy()` decides per call:

1. **No eligibility modifier** (or modifier returns a table whose eligibility columns, `medicaid_chip_elig_hisim`, `medicaid_chip_elig_rules`, `lawful_present`, `ptc_barred`, are `identical()` to base): `scenario_state := base_cal` objects by reference. No rebuild, no recompute, no copy. The evaluation calls the same functions as today (`eval_both`, `solve_premiums`, `eo_scenario`, `proj_ptc_full`) with the same arguments, so outputs are bit-identical by construction. Test: `check_defaults_identity.R` and `check_projection_identity.R` style comparison of `score_policy()` against the existing path for the permanent and temporary enhanced-credit scenarios.
2. **Eligibility changes**: compute the changed-row sets (singles rows, HIU rows) by diffing the modifier's output against `p_base`; rebuild singles columns for those rows and the family objects of 1a for changed HIUs only, and assemble full-size objects by row replacement. If a changed set is empty after diffing, fall back to path 1.
3. `eo_setup` for the scenario is built from the scenario state; in path 1 it is built once from the base and cached in `base_cal` lazily (computed on first use, not part of the calibration).

Care point for bit-identity of path 2 for the unchanged rows: assemble by copy-and-replace of rows, not by recomputing everything from a subsetted `fam`, so that numerical operations (`rowsum`, `oop`) see exactly the same inputs in the same order as the base. A test must compare path 2 against a full rebuild (section 6).

## 5. `score_policy(base_cal, scenario_spec)` API

```r
score_policy(base_cal, scenario_spec)
scenario_spec <- list(
  label        = "perm_ePTC",
  sched_scen   = applicable_pct_schedules()$enhanced,        # scenario PTC schedule (list as today)
  sched_base   = NULL,                                       # default base_cal$sched_base
  elig_modifier = NULL,                                      # function(p) -> p: edits medicaid_chip_elig_hisim, _rules, lawful_present, ptc_barred
  shifter_rule = "base_cell",                                # section 3: "base_cell" | "donor_cell" | "neutral"
  alpha_rule   = "base",                                     # section 3b: "base" | "scenario"
  offers       = list(mode = "none"|"perm"|"temp"|"kappa", kappa = NULL),   # kappa from prm$offer_kappa / offer_kappa_temp by mode
  premium_loop = "solve",                                    # "solve" (prm$silver_load aware) | "fixed" (base factors)
  bands        = c("0-50","50-100","100-138","138-200","200+"),  # coverage by FPL band; income variable below
  fpl_var      = "fpl_cell",                                 # which income measure defines bands [EM: report which]
  year         = 2026L                                       # Phase 2: base year only; projection years later (stay out of 13_projection)
)
```

`ptc_barred` (Switch B, P.L. 119-21 s. 71119): a person-level logical added by the modifier. Singles: `ptc_base_elig := ptc_base_elig & !ptc_barred` (also overrides `ptc_reporter`, matching "0% marketplace take-up", `score_matching_inventory.md:83-93`); families: `ptc_elig_m := ptc_elig_m & !ptc_barred` in `fm_ptc_eligibility()`. The barred can still buy full-price marketplace plans (they are `on_plan`). Whether barred people should also lose off-exchange access is not implied. The default column is all FALSE so Phase 1 outputs are unchanged.

Return value (a list, class `policy_score`):

```
$spec           spec echo + cm_params fingerprint (config path/preset or hash) + git commit if available
$coverage       data.table: scope (singles | families | total) x band x group (UN, MCD, ESI, MKT, OFF)
                with base, scen, change (millions of persons; families by member-person weights as fm_enrollment)
$premiums       factors scen (B, S, G), base; bench_pct; tier ratios; csr_load, phi_std, iterations
$offers         offers_lost_m, kappa, per-holder drop vectors (dv) or NULL
$ptc            list(full = list(base_B, scen_B, change_B, singles_B, families_B),
                     own_mkt_only = same, labeled "own-marketplace alternatives only (excludes SM1/SM2 and offer-dropped states)")
$diagnostics    R (scen), R0, converged flags, forced counts, n_changed_singles, n_changed_hiu, fast_path (TRUE/FALSE),
                shifter_rule, alpha_rule, runtime_s by stage
$state          (optional, include = "state") the scenario S, F, V0, for follow-on work
```

Dollar ledger (Phase 4: calendar to fiscal, ESI exclusion offset, Medicaid outlays) is explicitly not in Phase 2; `$ptc` keeps the slot.

## 6. Unit test plan: `choice_model/tests/test_scenario_state.R`

Real data (v4 file; skip loudly if absent), one base calibration per run (about 90 s, estimate from `setup_2026` logs) plus small cases built on a handful of HIUs.

1. **Pub flip, removal.** Take an HIU with a `pub` child and an adult. Modifier sets `medicaid_chip_elig_hisim = FALSE` (and `_rules`) for the child. Assert, against base: `mem$pub` FALSE for that child only; `on_plan` TRUE iff lawful; `kid_rank`/`rate_w` recomputed (a non-public child enters the three-oldest rule); `n_pub`, `n_on`, `n_off`, `rate_on`, `rate_off`, `split_ok`, `has_pubkid`, `pub_not_o*` match a from-scratch computation; `tc$N[["MCD"]]` for that HIU is 0 where it was 1 under `mS`, `EPO1`, `PUB`; `tc$N[["MKT"]]` up by 1 under `mS` (lawful) or `tc$N[["UN"]]` up (not lawful); `F$cal$shift[h, "mS"]` changes by `delta_MKT[cell] - delta_MCD[cell]` computed by hand.
2. **Zero silent "M".** After removing all Medicaid eligibility in a state set, for every alternative and every changed member `fm_member_cover(mem_scen, a) != "M"`; `PUB` is unavailable for HIUs with `n_pub == 0` even if the HIU's observed alternative was `PUB` (forcing test); `fm_enrollment` Medicaid for HIUs with no `pub` members is exactly 0 across all draws of premium factor.
3. **Singles forcing.** A single observed `MCD` with `elig_mcd` set FALSE: `cm_availability()` on scenario `d` has `MCD` FALSE; predicted MCD probability is 0; probabilities sum to 1.
4. **Row-wise equals full rebuild.** For a scenario with a few thousand changed HIUs, assemble the scenario state by the row-replacement path and compare to a full `build_families(p_scen)` + `fm_all_moments` + `fm_claims_all` + `fm_type_counts` + `fm_apply_shifters`: `identical()` on `mom`, `ca`, `tc`, `shift` (tolerance 0, as the bit-identity guard requires); unchanged rows identical to base.
5. **Fast path.** No modifier: `identical(scenario_state$F, base_cal$F)`; `score_policy` for permanent and temporary enhanced credits (with and without offers) equals the existing `eval_both` / `solve_premiums` / `eo_scenario` / `proj_ptc_full` results, exactly. Identity modifier (returns `p` unchanged) takes the same path.
6. **Round trip.** Modifier removes eligibility, then a second modifier restores it: scenario state equals base (`identical` on moments/tc/shift).
7. **Conservation.** For every HIU and alternative, `sum_t tc$W[[t]]` equals the HIU's modeled person weight; `sum` of predicted enrollment over types equals the total; probabilities sum to 1 for all rows (singles and families).
8. **Medicaid gain.** Modifier sets `pub` TRUE for a previously non-public child: `tc$N[["MCD"]]` rises, `rate_w`/`kid_rank` recomputed, availability of `PUB`, `EPO*`, `ECD*` (if offer) turns on.
9. **Switch B.** `ptc_barred = TRUE` for an HIU's members: `ptc_base_elig` FALSE, scenario PTC 0, full-price marketplace still available.
10. **Offer variants.** `eo_setup` built from the scenario state carries the changed `pub`/`on_plan` (the variants are not copies of the base HIU table).
11. **Shifter rules.** `donor_cell` and `neutral` rules (if built) agree with `base_cell` for unchanged rows and differ only for displaced members' rows; `neutral` gives zero MKT/ESI delta for them.
12. **API.** Unknown spec names error; return structure present; `coverage` totals reconcile with `base_eval` in the fast path.

## 7. Runtime and memory estimates (estimates, not measurements)

Anchors from the run logs of 2026-11-28: base setup (`setup_2026`: build, moments, calibration for singles and families) 83-95 s on this machine; one projection-year `proj_build` (rebuild singles and families data plus `fm_all_moments` + `fm_claims_all` for the new year) 15.7 s; one `solve_premiums` household loop 6 s; `eo_scenario` for permanent offers about 1-2 min (from the identity runs, not isolated).

Runtime of a scenario state build:
- Fast path: 0 s extra.
- Full rebuild of a scenario (singles + families from `p_scen`, moments, claims, type counts, shifters): about 16 s (the `proj_build` figure), plus `eo_setup` (three family variants, each a table copy and `fm_ptc_eligibility`: a few seconds).
- Row-wise path: cost scales with the changed share of HIUs `f`; moments and claims cost about `16 s * f` plus fixed overhead for `build_families(p_scen)` itself (the `Sp` draw loop is part of the 16 s; passing `Sp = base$Sp` to skip it is an easy saving I have not measured). Estimate 4-10 s for a repeal affecting under 15% of HIUs. Then `score_policy` evaluation is the same as today's runs.
- Medicaid-loss tests need baseline plus scenario; with the premium loop and offers on, expect about 2-4 minutes per scenario after the one-time 90 s calibration, on one core. Sensitivity bracket runs (Session 14, Config A, beta +/-20%) each need their own `base_cal` (about 90 s + scenario).

Memory (arithmetic; to be measured with `object.size`/`gc()` in the first implementation step):
- `Sp`: 64,539 members x 100 draws x 8 B = 51.6 MB (shared, not duplicated; share by reference).
- `tc` (N and W for 5 types: 10 matrices of H x 26 doubles): at most 10 x 64,539 x 26 x 8 B = 134 MB if H were as large as the member count; real H is smaller (HIUs hold at least one modeled member, probably well under 40,000), so about 50-130 MB per state. A scenario copy of `tc` is the largest duplicate; row-replacement in place on a copy still copies the touched matrices, about 60-130 MB.
- `F$cal$shift` and `F$A0`: one H x 26 matrix each, 13 MB at H = 64,539 (less in reality).
- `F$mom`: 32 keys x (e, v) x H x 8 B = 33 MB at the upper bound (2019 form; the 2021 form is out of scope for offers and projections).
- `eval_both` transients: several H x 26 matrices (V, A, P, G1, C): about 5 x 13 MB.
- So a scenario state adds roughly 100-250 MB on top of the base state (the R processes seen on the current runs held 1.4-3 GB resident, including the person file and data.table copies; I did not measure the base state alone). Fits the 16 GB, one-or-two-process constraint; the Medicaid sensitivity grid should run scenarios sequentially in one process and drop the scenario state after scoring (`include = "state"` off by default).

## 8. Proposed build order (after your review)

1. Refactor without behavior change: extract `fm_apply_shifters()` (used by `calibrate_member_shifters`' `shift()` and by scenarios); add `Sp`-reuse argument to `build_families`; `ptc_barred` default column. Verify `check_defaults_identity` and `check_projection_identity` unchanged.
2. `calibrate_baseline()` returning `base_cal` (wraps today's setup + base eval + `b0` + holders). Verify base numbers equal today's.
3. `build_scenario_state()` with the fast path and the row-wise path; forcing with scenario reachability; `eo_setup` from scenario state. Tests 1-10.
4. `score_policy()` with coverage by FPL band, premiums, offers, both PTC measures. Fast-path identity tests against existing scripts.
5. Shifter-rule switch (section 3) and `alpha_rule`, after you and the owner choose the reference rule.

## 9. Open questions for the reviewer

1. Section 3: which option is the reference rule, and do you want B and C built as sensitivity rules in this phase?
2. Section 3b: keep base `alpha` as the default (my proposal), recompute as sensitivity?
3. `fpl_var` for the FPL-band tables: `fpl_cell` (projected-income cells, what the shifters use) or annual `fpl` (what CBO's 61377 bands probably use; I have not verified)? The two differ for CMS-mapped marketplace enrollees.
4. Should Switch B bar off-exchange purchase as well, or only the credit?
5. The projection years: Phase 2 builds the 2026 state only. A year-t `base_cal` would come from `proj_build()` (the other programmer's area). I propose `score_policy()` accept a `base_cal` constructed by that code later and make no assumption about year inside.
