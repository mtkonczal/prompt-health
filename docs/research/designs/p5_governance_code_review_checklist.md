# Phase 5 Governance: Human Code Review Checklist (DRAFT, 2026-12-06)

**Gate:** `docs/NewPath.md` section 7, item 2: a human inspects the credit formula, the affordability firewall, CSR assignment, and the family alternative mapping before any public number.

**Scope:** `choice_model/R/01_plan_design.R`, `03_singles_data.R`, `04_utility.R`, `07_family_data.R`, `08_family_utility.R`, plus the places the credit formula and CSR assignment are repeated (section 6) and the observed-alternative mapping in `09_family_calibrate.R` (section 5). Statutory values themselves are checked in `p5_governance_statute_checklist.md`; this file is about whether the code implements them correctly.

**Line numbers** are for the working tree on 2026-12-06 (`cd81534` plus uncommitted Step 2 edits). `09_family_calibrate.R` was being edited for Step 2 (D69 `fm_pool_zero_cells`) when this was drafted; re-check its line numbers after the Step 2 commit.

**Reference spec:** `hisim2_spec/01_household_choice.md` (sections cited as "spec s. N"). Known intentional departures from CBO's released code are listed in `reviews/2026-12-01_neon_review/01_code_audit.md` section 1.7.

**How to record the review:** for each question, write `OK`, `ISSUE (description, file:line)`, or `UNSURE`. An `ISSUE` becomes a GitHub issue or a `DECISIONS.md` row; fixes that change empirical meaning go behind a default-OFF switch (CLAUDE.md rule 1).

---

## 0. Cross-cutting findings to resolve first

1. **Unit tests of the statutory formulas are not in the gate suite.** `choice_model/ops/run_gates.sh:31` runs 21 named tests. It does NOT run `test_core.R` (the only direct tests of `oop`, `applicable_pct`, `ptc_amount`, `aca_age_curve`, `poverty_line_2025`, `uninsured_cost`, `log_eu`), `test_ledger.R` (FICA, OASDI, ledger arithmetic), `test_generosity.R`, `test_generosity_csr.R`, `test_transition.R`, `test_p5_mbk_ecd.R`, or `test_p5_mbk_ecd_v5a.R`. The loop also skips any listed file that is missing (`[ -f ... ] &&`), silently. Reviewer: confirm whether this is intended and whether `test_core.R` and `test_ledger.R` should be added.
2. **No direct unit test of the IRC 36B(b)(2)(A) family credit cap.** The Wave 1 fix (D66) is covered only by an aggregate snapshot (`choice_model/tests/test_scenario_state.R:193-196`, perm-offer PTC change 50.246B / 37.307B).
3. **No test exercises `family_glitch = "1"` or `"2"`.** Only the env-shim mapping is checked (`choice_model/tests/test_params.R:104`).
4. **Tests assert the coded values, not the sources.** `test_core.R:24-29`, `:63`, `:65-66` compare functions to numbers typed by the same authors. They protect against regressions, not against a wrong statutory value. The statute checklist is the independent check.
5. **Two neon audit items remain unfixed** (low severity, `01_code_audit.md` 1.6): kid age-rating rank among non-public rather than lawful children (`07_family_data.R:50-52`), and the Switch B disabled-dependent caretaker exemption (`17_switches.R:137-138`).
6. **Stale comments after Step 2 edits:** `18_ledger.R:33` and `18_esi_contrib.R:166` still say the OASDI wage cap is not modeled, but `esi_passthrough_oasdi_cap` (`00_params.R:489`, `18_esi_contrib.R:171-180`) and `ledger_esi_budget_split` (`18_ledger.R:283-297`) now model it. `00_params.R:454` says `pov_scale` is relative to "the 2026 guidelines" while `poverty_line_2025()` (`00_params.R:704-709`) encodes the 2025 guidelines. `24_public_option_rf.R:136` cites `applicable_pct_schedules()$enhanced_2026`, which does not exist (`00_params.R:716-731` defines `current_law_2026` and `enhanced`).

---

## 1. `choice_model/R/01_plan_design.R` (122 lines)

**Supposed to implement:** one OOP function used everywhere (spec s. 4, s. 10 problems 2 and 4, s. 12); OOP moments over 16 health states; AV on a standard population; the federal default age curve; the applicable percentage; the premium tax credit amount.

**Functions and line ranges to read**

| Function | Lines | Role |
|---|---|---|
| `oop()` | 14-25 | Deductible, pre-deductible share `c0`, coinsurance `c1`, MOOP `M` |
| `oop_moments()` | 29-33 | Mean and variance over states |
| `plan_av()`, `solve_deductible()` | 37-52 | AV on a weighted population (reported, not targeted) |
| `cm_generosity_m()` | 63-84 | Induced-demand multiplier (default OFF) |
| `aca_age_curve()` | 88-100 | Federal default curve, ages 0-64 |
| `applicable_pct()` | 104-110 | Linear interpolation, below-133 flat rate, NA above `max_fpl` |
| `ptc_amount()` | 116-122 | Benchmark minus required contribution, floored at 0 |

**Questions**

1. `oop()`: with `c0 = 1` (the only value used in production: `04_utility.R:65`, `08_family_utility.R:81`, `:83`), is the result `min(s, D)` below the deductible and `min(D + c1 (s - D), M)` above? Does the final `pmin(out, M)` (`:22`) ever bind below the deductible (only if `D > M`)?
2. `applicable_pct()`: `stats::approx(..., rule = 2)` extends the end values. For `current_law_2026`, is every `fpl < 133` correctly overwritten by `below_pct` (`:107`), and is exactly 133 assigned 3.14 (statute: "133% up to 150%")? For `enhanced`, is 8.5% held above 400% (`rule = 2`, `max_fpl = Inf`)?
3. `ptc_amount()`: `share` multiplies the required contribution (`:118`). Families always pass `share = 1` (`08_family_utility.R:122`, `:158`); singles pass `bench_share` (`04_utility.R:38`). Is that the intended allocation of the tax unit's contribution? Is `magi` floored at zero (`pmax(magi, 0)`) the right treatment of negative MAGI?
4. `ptc_amount()` does not itself cap the credit at the premium of the plan bought; the cap is applied by callers (section 6). Confirm every caller caps.
5. `aca_age_curve()`: ages below 15 collapse to the age-0 factor (`:98`), ages above 64 to 64 (`:97`). Any caller passing ages 65+ (held-constant members are excluded first)?
6. AV: `plan_av()` uses `c0 = 1` default and the privately insured under-65 population (`03_singles_data.R:186-201`). Is it disclosed that own-population AVs differ from the 60/70/80/73/87/94 metal levels?

**Known past bugs fixed here:** none in the neon audit; the single `oop()` exists to avoid CBO's released-code inconsistencies (spec s. 10).

**Tests:** `test_core.R:9-29`, `:63`, `:65-66` (not in `run_gates.sh`); `test_generosity.R`, `test_generosity_csr.R` (not in gates); indirectly every identity gate.

---

## 2. `choice_model/R/03_singles_data.R` (201 lines)

**Supposed to implement:** the single-person HIU choice data (spec s. 2, s. 3): who is held constant, eligibility for each alternative, the benchmark premium, projected income for the credit, the affordability firewall, observed base-year choice, shifter cells (CBO bands, spec s. 4 and s. 8).

**Functions and line ranges to read**

| Function / block | Lines | Role |
|---|---|---|
| `person_benchmark()` | 42-60 | State age-21 base from one-person tax units (weighted median), age-rated; `bench_share` within tax unit |
| `project_ptc_income()` | 69-82 | Projected income and reporter status; `magi_proj` from 2025 guidelines |
| `cm_single_ptc_base_elig()` | 91-98 | Credit eligibility before the income test, incl. M4 bar, `ptc_barred`, MediKids `ptc_mk_keep` |
| `build_singles()`: held constant | 109-117 | CBO hold rules as far as the CPS identifies them |
| `build_singles()`: eligibility and firewall | 125-144 | `elig_esi`, `elig_mcd`, `elig_mkt`, worker contribution, `affordable_esi` |
| `build_singles()`: observed choice and off-dominance | 148-165 | Priority ESI > MCD > MKT > OFF > UN; O4 relabel |
| `build_singles()`: cells | 169-174 | Age band x FPL band |
| `build_plan_designs()` | 186-201 | Plan table and own-population AV |

**Questions**

1. Firewall (`:138`): the single worker is barred if `elig_esi & ee_single <= 9.96% x magi_proj`. Is `magi_proj` the household income of the worker's tax family (it is tax-unit MAGI, `pe_aca_magi_2026`, `:120`), and is testing the KFF average single contribution ($1,530, `00_params.R:169`) instead of the lowest-cost self-only option disclosed as an approximation?
2. Is `elig_esi = NOW_OWNGRP == 1 | ESICOULD == 1` (`:125`) a reasonable proxy for "eligible for an employer plan that provides minimum value"? Minimum value is not tested anywhere.
3. `cm_single_ptc_base_elig()` (`:95`): the reporter override (`ptc_reporter == TRUE`) bypasses lawful presence? Read `:73` and `:76`: `ptc_reporter` already requires `lawful_present`. Confirm.
4. `cm_single_ptc_base_elig()` (`:96`): with `mcd_credit_bar = TRUE`, everyone flagged `elig_mcd` (rules OR reporters) is barred unless `ptc_mk_keep`. Is barring Medicaid reporters who are ineligible on the rules consistent with how the credit treats people who are not actually eligible for Medicaid?
5. `project_ptc_income()` (`:80`): `magi_proj` is rebuilt from `fpl_proj` with `poverty_line_2025(tax_unit_size, GESTFIPS)`. Does PolicyEngine's `pe_aca_magi_fpl_pct` use the same guideline and household size (the comment at `00_params.R:699-700` says it matches; verify on a sample)?
6. `person_benchmark()` (`:45-51`): the state base premium is a weighted median of `pe_slcsp_tu / ac` over one-person tax units; one-person units keep PolicyEngine's rating-area SLCSP. Is the federal age curve right for every state (see statute checklist B8)?
7. Off-dominance relabel (`:160-165`): uses `s$bench_share` (Wave 1 fix). Confirm it uses the same credit definition as `cm_premiums()` (`04_utility.R:37-38`), including `max_fpl`.
8. Held constant (`:110-113`): the singles hold rule differs from families (`07_family_data.R:18-22`): ESI as a non-policyholder holds a single at any age; the Medicaid+ESI hold has no age limit here. Intended (`20_kids_switch.R:29-31` documents the difference)?
9. Observed choice (`:148-153`): non-lawful people reporting marketplace coverage are recoded OFF (`:151`). Reasonable?

**Known past bugs fixed here:** base-year off-dominance relabel passed `share = 1` instead of `bench_share` (neon audit 1.2; 17 rows, 0.063M persons; fixed in Wave 1, accepted in D66). Projection years froze `obs` to the 2026 value at the same time (`13_projection.R`, Wave 1).

**Tests:** `test_params.R` (benchmark scaling, `:163`); `test_esi_contrib.R:80` (singles firewall uses the worker's own contribution); `test_p5_medikids.R` (`cm_single_ptc_base_elig` and `ptc_mk_keep`); `test_core.R` (`project_ptc_income`, `poverty_line_2025`; not in gates); `test_displaced_income.R`; identity gates `ident_legacy`, `ident_new`.

---

## 3. `choice_model/R/04_utility.R` (193 lines)

**Supposed to implement:** single-person utility, 2019 linear CARA form and 2021 expected log utility (spec s. 4, s. 9); net premiums after the credit; CSR variant assignment; uninsured cost (2021 deck structure); availability including the budget constraint and observed-choice forcing (spec s. 3).

**Functions and line ranges to read**

| Function | Lines | Role |
|---|---|---|
| `log_eu()` | 24-26 | Expected log consumption with a floor |
| `cm_premiums()` | 32-58 | Credit, tier gross premiums, net premiums, **CSR assignment (`:46-50`)** |
| `cm_oop_moments()` | 61-87 | Plan, Medicaid, uninsured moments; 2021 state costs |
| `uninsured_cost()` | 97-113 | Paid, debt, cost at theta; wealth variant |
| `cm_base_utility()` | 115-138 | 2019 form; marketplace silver uses the CSR variant (`:119-124`, `:130`) |
| `cm_log_utility()` | 143-154 | 2021 form |
| `cm_availability()` | 159-193 | Eligibility, budget test (`:165`), forcing (`:172-185`), O4 (`:189`) |

**Questions**

1. Credit formula in `cm_premiums()` (`:37-38`): eligibility is `ptc_base_elig & fpl_proj <= max_fpl`, benchmark `bench_own x fv[["S"]]` (silver factor from the premium loop). Is scaling the benchmark by the silver factor (not a separate SLCSP recomputation) correct under silver-only CSR loading (D11)?
2. Net premium (`:45`): `pmax(gross - ptc, 0)` per tier. The credit actually used is `min(ptc, gross_tier)`; confirm the ledger uses the same (`18_ledger.R:91`).
3. **CSR assignment** (`:47-50`): CSR only if credit-eligible AND `ptc > 0`, by `fpl_proj` at 150/200/250. (a) Is the positive-credit condition right (statute checklist B5)? (b) Reporters with clamped income (`fpl_proj` in [100, 400]) get CSR by clamped income: intended? (c) CSR applies only to marketplace silver (`mS`), never `oS` (`:130`, `:133`): correct.
4. `cm_oop_moments()` (`:69-70`): uninsured cost uses annual `fpl` and `income`, not projected. Intended?
5. `cm_availability()` (`:165`): an alternative is unavailable if `C >= budget_frac x income & C > 0` (`budget_frac = 0.30`, `00_params.R:162`). With income <= 0, every positive premium is unavailable. Check the count of forced observed choices reported in run logs.
6. Off-dominance after forcing (`:189`): units with `ptc > 0` lose off-exchange options even if observed off-exchange. Confirm this is the intended O4 behavior (D19) and that it is applied in every scenario path (the neon audit found `run_families.R` missed it; see section 4).
7. 2021 form (`:143-154`): marketplace silver uses the CSR variant's state costs (`:147`). Is `log_cons_floor = 1000` (`00_params.R:63`) disclosed as an assumption that makes floor-bound households price-insensitive?
8. Uninsured cost (`:105`): kappa is divided by `spend_scale` so payments stay at the MEPS fit. Confirm the arithmetic with `test_core.R:81-85`.

**Known past bugs fixed here:** uninsured debt was `billed - paid` before 2026-11-25 evening (comment `:91-92`).

**Tests:** `test_core.R` (`uninsured_cost` `:81-85`; `cm_base_utility` 2019 and 2021 around `:139-150`; not in gates); `test_scenario_state.R` (`cm_premiums`, `cm_availability` through scenario equality); identity gates.

---

## 4. `choice_model/R/07_family_data.R` (192 lines)

**Supposed to implement:** multi-person HIU data, pass 1 (spec s. 2): held-constant members, offers from up to two heads, age-rated family premiums with the three-oldest-children rule, projected income, the post-2023 affordability firewall, observed HIU and member coverage, cells, and the member spending draws (2021 deck slide 30).

**Functions and line ranges to read**

| Function / block | Lines | Role |
|---|---|---|
| `fm_member_held_constant()` | 18-22 | Hold rules for family members |
| `build_families()`: members, offers, age rating | 36-53 | `pub`, `lawful`, `offer`, `kid_rank`, `rate_w`, `on_plan` |
| `build_families()`: HIU table | 57-65 | HIU income, FPL, MAGI from the first head |
| `build_families()`: offers | 69-86 | Up to two offers, policyholders first; imputed offer `:78-79` |
| `build_families()`: projected income and firewall call | 89-105 | |
| `build_families()`: observed choice and cells | 108-124 | HIU `obs`, member `obs_type` |
| `build_families()`: draws | 127-144 | `family_draws = 100`, fixed seed, RNG state restored |
| **`fm_ptc_eligibility()`** | 154-192 | **Affordability firewall and member credit eligibility** |

**Questions**

1. **Firewall, employee vs. family (2023 rule).** `affordable_family = (offer1 | offer2) & esi_ee_contrib_family <= cut` (`:157`); the worker is barred by `self_aff` (`:158-159`, `:180`). Does the firewall use the employee-only contribution for the worker and the family contribution for related individuals, so a worker with affordable self-only and unaffordable family coverage is barred while the family stays eligible? (Expected yes; check `:178-180` member by member.)
2. **Family glitch switch.** With `family_glitch` `"1"` or `"2"`, `affordable_family := self_aff1 | self_aff2` (`:173`). Does this reproduce the pre-2023 rule for every member, including the worker? With `"2"`, reporters lose the override (`:177`). No test covers either value (section 0 item 3).
3. **Two-person HIUs under `esi_ee1_tier = TRUE`.** The firewall still tests the family contribution (`:157`) while `fm_premiums()` charges the employee-plus-one tier (`08_family_utility.R:141-142`). Is this inconsistency intended (statute checklist A10)?
4. **Which income.** `cut` uses `hiu$magi_proj` (`:155`), which comes from the first head's tax unit (`:63`). When an HIU spans more than one tax unit, is the first head's tax-unit MAGI the right household income for the affordability test and the credit?
5. **Two offers at different firms (T2b).** Each offer is tested on its holder's contribution (`:162-164`). A spouse with an unaffordable own offer is barred if the other spouse's family coverage is affordable (`:162`). Is that the regulation's result for a related individual eligible through the other spouse?
6. **Credit eligibility without a lawful head.** `ptc_elig_m := on_plan & !ptc_barred & (rep_ok[h] | ...)` (`:178`). `on_plan = lawful & !pub` (`:53`). Reporter override `rep_ok` comes from `any(NOW_MRKS == 1 & lawful)` at the HIU level (`:58`, `:89`). Does the override reach members whose own income or offer would bar them? (It does by design; confirm it is disclosed.)
7. **Imputed offer** (`:78-79`): HIUs with observed ESI but no head offer get an offer at the first head's MTR. How many HIUs and persons (reported in run logs)? Does the imputed offer enter the firewall (it does, through `offer1`)?
8. **Age rating** (`:50-52`): ranking is among `A_AGE < 21 & !pub`, so in mixed-status families a lawful child can get `rate_w = 0` on a marketplace plan (neon audit 1.6 item 1, 6 HIUs on v4; unfixed).
9. **Children counted as `pub`** are cover `M` in every marketplace alternative and never on a family nongroup plan. Is that consistent with the credit rule (a Medicaid-eligible child cannot get a credit, IRC 36B(c)(2)(B))?
10. **Cells** (`:119-124`): based on the first head's age and HIU FPL. Same band edges as singles (`03_singles_data.R:173-174`)?

**Known past bugs fixed here:** pass 1 applied the family affordability test to everyone, so workers with affordable self-only coverage were wrongly eligible (comment `:103-104`); fixed 2026-11-25 with the SMk alternatives (`08_family_utility.R:16-21`). CPS hours bug fixed in D42 (affects Switch B, not this file).

**Tests:** `test_esi_contrib.R:77-79` (`affordable_family`, `self_aff1/2` under T2b); `test_scenario_state.R:96-101` (`fm_ptc_eligibility` slim-input identity); `test_offer_mix.R`, `test_offer_two_way.R` (`build_families` with `gain_pids`); identity gates. No test of `family_glitch`.

---

## 5. `choice_model/R/08_family_utility.R` (343 lines) and family alternative mapping

**Supposed to implement:** CBO's 20 family alternatives for HIUs with up to two offers plus 6 `SMk` alternatives (worker on self-only ESI, family in the marketplace) added for the 2023 rule (spec s. 3; neon audit 1.7); member coverage codes; family OOP; family premiums and credit with the 36B(b)(2)(A) cap; CSR assignment; availability; GNL allocations (2021 deck slide 32); member shifters summed to the HIU (spec s. 4, slide 25).

**Functions and line ranges to read**

| Function | Lines | Role |
|---|---|---|
| `fm_alts`, `fm_tier`, `fm_types` | 38-43 | Alternative list (order matters for tie-breaking, see Q8) |
| `fm_member_cover()` | 45-60 | Coverage code per member per alternative (F, S, D, M, U) |
| `fm_member_type()` | 63-67 | Coverage type for counts and shifters (D counts as ESI) |
| `fm_oop_moments()` | 72-91 | Family OOP; family multiplier on D and M (`:78-81`) |
| `fm_all_moments()` | 95-109 | Per-alternative moments, CSR silver variants |
| **`fm_premiums()`** | 115-183 | **Family credit (`:121-122`), 36B cap (`:129-133`), CSR (`:134-136`), ESI tiers (`:140-145`), SMk credit and CSR (`:156-173`)** |
| `fm_base_utility()`, `fm_log_utility()` | 185-234 | 2019 and 2021 forms |
| `fm_availability()` | 236-262 | Availability, split rule, budget test, O4 |
| `fm_type_counts()`, `fm_dual_weights()` | 268-293 | Counts and dual reporting |
| `fm_alpha()` | 302-336 | GNL allocations |
| `fm_observed_alt()` (in `09_family_calibrate.R`) | `09_family_calibrate.R:33-56` | Maps each HIU's observed member coverage to the best-matching alternative |
| `fm_member_cells()`, `fm_pool_zero_cells()`, `calibrate_member_shifters()` | `09_family_calibrate.R:99`, `:149`, `:170` | Member shifter cells and calibration (Step 2 edit in progress) |

**Questions**

1. **Family credit** (`:121-122`): benchmark `base21 x fv[["S"]] x rate_elig` (eligible members only), required contribution at the full household applicable percentage (`share = 1`). Is the required contribution correctly NOT reduced when some members are barred?
2. **36B(b)(2)(A) cap** (`:129-133`): `ptc_on[, t] = pmin(ptc, gross_elig[, t])`; net premium `gross_on - ptc_on`. Is `gross_elig` (eligible members' share of the tier premium) the right cap, and is the barred worker's own premium paid in full? Same for SMk (`:163-165`).
3. **CSR** (`:134-136`, `:170-171`): same rule as singles (credit-eligible, `ptc > 0`, 150/200/250). For SMk, CSR is based on `ptc_k` of the non-taker members. Correct?
4. **Coverage codes** (`:45-60`): in `mB/mS/mG`, non-lawful members are uninsured (`:57`); in `oB/oS/oG`, all non-public members are on the plan (`:58`). In SMk, the taker is `S`, public members `M`, lawful others `F` (`:59`). Matches spec s. 3?
5. **ECD (dual coverage)** (`:54`): children who are `pub` and under 19 are `D` (on the family plan with Medicaid secondary). ECD1/ECD2 premiums use `n_mod` (`:150`). D members pay `mcd_oop_share` (`:84`). D37a (ECD1 uncalibrated) is open; is the reviewer comfortable with D counting as ESI in `fm_member_type()` (`:66`)?
6. **ESI tiers** (`:140-145`): default two tiers (single if `n == 1`, family if `n >= 2`) on `n_mod` (modeled members only, `:148`), not total HIU size. With held-constant members outside the model (e.g., a 65+ spouse), is the tier right?
7. **Family OOP** (`:78-81`): deductible and MOOP times 2 for 2+ members on the plan, applied to pooled spending; no embedded individual limit (statute checklist B6).
8. **Observed-alternative mapping** (`09_family_calibrate.R:33-56`): the HIU's observed alternative is the eligible alternative whose member types best match observed member types (weighted), ties broken by `fm_alts` order (`ties.method = "first"`), so EF1 beats ECD1 and EF1 beats EF2 on ties unless `fam_ecd_shifter` breaks ties by observed duals (`:42-50`). Is first-in-order a defensible tie rule? How large is `matched_share` and `forced` in the base-year logs?
9. **Availability** (`:236-262`): `EPO/ECD` need `split_ok` (0 < public members < modeled members, spec s. 3 corrected condition); `S` alternatives need 2+ modeled members; SMk needs a remaining lawful non-public member. O4 removes off-exchange options when `ptc > 0` and all plan members can buy on the exchange (`:258`).
10. **GNL allocations** (`:302-336`): D members count half to ESI and half to PUB; off-exchange alternatives reuse marketplace shares; SMk pooled. Matches 2021 deck slide 32 and CBO code lines cited at `:299`?
11. **Zero-target cells** (Step 2, D69): `fm_pool_zero_cells()` merges an empty cell with its FPL-band siblings. Reviewer should confirm it is a no-op on `v4` (bit-identity gates) and read its unit test (`choice_model/tests/test_fam_cell_pool.R`, new, in `run_gates.sh:31`).

**Known past bugs fixed here:** Bronze PTC spillover onto barred members in mixed-eligibility families (neon audit 1.1, HIGH; 257 HIUs current law, 693 enhanced; fixed in Wave 1 by `gross_elig`, accepted in D66). `run_families.R` omitted post-forcing off-dominance (neon audit 1.3; fixed Wave 1). Mixed-status `kid_rank` (1.6 item 1) open.

**Tests:** `test_core.R:150-165` (`fm_oop_moments`, `fm_base_utility` 2019/2021; not in gates); `test_scenario_state.R` (`fm_premiums`, `fm_member_cover`, `fm_alpha`, aggregate PTC snapshot `:193-196`); `test_p5_kids.R`, `test_p5_mbk.R`, `test_p5_mbk_b.R` (MediKids variants and the 36B(c)(2)(D) `k` variant); `test_fam_cell_pool.R` (new); `test_ecd_shifter.R`; identity gates.

---

## 6. Where the credit formula and CSR assignment are repeated

A reviewer should confirm each copy agrees with sections 1 to 5. A change to the credit in one place without the others would silently split utility from outlays.

| Location | What it computes | Agrees with |
|---|---|---|
| `01_plan_design.R:104-122` | `applicable_pct`, `ptc_amount` | (definition) |
| `03_singles_data.R:160-165` | Base-year credit for the O4 relabel (current law) | `04_utility.R:37-38` |
| `04_utility.R:37-50` | Singles credit, net premium, CSR | |
| `08_family_utility.R:121-136`, `:156-173` | Family and SMk credit, cap, CSR | |
| `14_ptc_full.R:32`, `:40`, `:44` | Full federal PTC outlay (capped at `gross1_elig`) | `08_family_utility.R:129-133` |
| `13_projection.R:249` | Projection-year PTC (capped at `gross1_elig`) | same |
| `16_scenario.R:456`, `:460` | Own-marketplace PTC (`p2_ptc_own_mkt`) | same |
| `18_ledger.R:89-120` | Ledger PTC total and revenue part (singles `:91`, families `:99-115`) | `14_ptc_full.R` (comment `:86-87` says same arithmetic) |
| `26_medicare_buyin.R:241-242` | CSR in the Buy-In module | `08_family_utility.R:134-136` |
| `10_premium_loop.R:31`, `:49-67`, `:215-220` | CSR silver claims in the premium loop | `04_utility.R:47-50` |

---

## 7. Reviewer sign-off

| File | Reviewer | Date | Commit reviewed | Open issues (file:line) |
|---|---|---|---|---|
| `01_plan_design.R` | | | | |
| `03_singles_data.R` | | | | |
| `04_utility.R` | | | | |
| `07_family_data.R` | | | | |
| `08_family_utility.R` + `09` mapping | | | | |
| Section 6 copies | | | | |
