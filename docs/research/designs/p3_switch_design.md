# Phase 3 switches as modifier functions: design (for review; no switch code written)

Branch `p3-prep`. Scope: `p3_switch_a(states)` (end ACA adult-expansion eligibility in a state set) and `p3_switch_b(states)` (P.L. 119-21 sec. 71119 work-requirement bar) as `elig_modifier` functions for `score_policy()` (`R/16_scenario.R`). Nothing here has been run as a scenario; the only data I read are eligibility counts (population sizes, not outcomes). **Sources are marked: [code] = read in this repo or in the PolicyEngine package installed in the main checkout's venv (`base_file/policyengine/.venv/.../policyengine_us`, version 2.153.8); [data] = counted in `asec2026_persons_v4.rds`; [unverified] = not checked against a primary source by me.**

## 1. Which person-file columns identify ACA expansion adults

**The chain, [code]:**
- PolicyEngine (PE) computes `medicaid_category` per person (`policyengine_us/variables/gov/hhs/medicaid/eligibility/categories/medicaid_category.py`). The category `ADULT` is the adult expansion group of 42 CFR 435.119 (`is_adult_for_medicaid = is_adult_for_medicaid_fc & is_adult_for_medicaid_nfc`). The financial test uses a STATE parameter, `parameters/gov/hhs/medicaid/eligibility/categories/adult/income_limit.yaml` (`income_limit[state]`: 1.38 in expansion states, `-inf` where there is no adult group, 1.00 for Wisconsin); the non-financial test is the age range, not Medicare-entitled, not mandatory-SSI, and the child-coverage requirement for parents.
- The category hierarchy matters for repeal: `PARENT` (mandatory parent/caretaker group, 42 CFR 435.110) is evaluated BEFORE `ADULT` ("ACA rules under 42 CFR 435.119 prohibit enrollment in the Adult expansion group if the individual is eligible for a different mandatory coverage group", same file). So parents who qualify under their state's parent limit are `PARENT`, not `ADULT`, and stay eligible in a repeal; only parents between the parent limit and 138% FPL are `ADULT`.
- `base_file/policyengine/run_pe.py:226-229` writes `pe_medicaid_category` (the PE category string), `pe_medicaid_eligible` (`is_medicaid_eligible`: category != NONE and immigration-status eligible and, from 2027, the work-requirement condition, see section 3) and `pe_medicaid_group`, which maps `ADULT` to `"aca_expansion_adult"` (`MEDICAID_GROUP`, run_pe.py:68-83) and sets `"not_eligible"` where `pe_medicaid_eligible` is FALSE.
- `base_file/R/09_medicaid_adjust.R:78-79`: `medicaid_chip_elig_rules := pe_medicaid_eligible | pe_chip_eligible`; `medicaid_chip_elig_hisim := medicaid_chip_elig_rules | cov_medicaid == 1` (rules OR the person REPORTS Medicaid). These two are the columns the model reads (`build_singles` 03:106, 118; `build_families` 07:34, 53).

**Proposed identification of the Switch A population:** a row is an expansion adult iff `pe_medicaid_eligible == TRUE & pe_medicaid_category == "ADULT"` (equivalently `pe_medicaid_group == "aca_expansion_adult"`) and `GESTFIPS` is in the chosen state set. Not FPL: PE's Medicaid income test is monthly MAGI against the 2026 guideline (`pe_medicaid_income_level`), while the model's FPL is annual MAGI against the 2025 guideline (`pe_aca_magi_fpl_pct`), so FPL bands do not align with the category (see counts below).

**[data] counts, under 65, millions (weights `wgt`):**

| Group | Rule-eligible | `hisim` (rules or reports) |
|---|---|---|
| `aca_expansion_adult` / `ADULT` | 19.55 | 19.55 |
| `parent_caretaker` / `PARENT` | 4.46 | 4.46 |
| children (`INFANT`, `YOUNG_CHILD`, `OLDER_CHILD`) | 26.23 | 26.23 |
| aged/disabled/SSI | 4.78 | 4.78 |
| `not_eligible` / `NONE`, reporting Medicaid only | 0 | 17.13 (reporters-only) |
| `not_eligible` with category `ADULT` or `PARENT` (`pe_medicaid_eligible` FALSE; the reason is not in the file, probably immigration status), reporting | 0 | 0.38 |

- ADULT-category adults by annual FPL band (`pe_aca_magi_fpl_pct`): below 50%: 6.40M; 50-100%: 5.78M; 100-138%: 5.58M; above 138%: 1.80M (the monthly-versus-annual mismatch).
- Of the 19.55M, 8.02M report Medicaid (`cov_medicaid == 1`) and 15.48M have adjusted Medicaid (`cov_medicaid_adj == 1`, after the base file's imputation, `09_medicaid_adjust.R`). The observed base-year choice is the adjusted coverage, so a repeal displaces up to 15.5M adults' observed Medicaid.
- States with NO ADULT-eligible person in the file: AL, FL, GA, KS, MS, SC, TN, TX, WY (FIPS 1, 12, 13, 20, 28, 45, 47, 48, 56). Every other state and DC has some (Wisconsin 0.31M, via its limit of 1.00). **This differs from the hard-coded "nonexp" list in `R/11_employer_offers.R:160`, which includes Wisconsin (55).** My quick read of the PE income-limit yaml also listed ID, ME, NE, UT, VA as `-inf` at their first entry, but the data show ADULT-eligible people there (0.155, 0.088, 0.094, 0.275, 0.528M), so later dated entries exist that my parse missed; **use the data-derived set, not my parse.** I did not check each state's expansion date or trigger law against a primary source [unverified].

**Not identified by the columns:** reporters-only adults (13.25M aged 19-64, `hisim` TRUE and `rules` FALSE, category `NONE`; 2.74M of them in the nine states without an adult group). Many are probably expansion enrollees whose annual income exceeds 138% in some months (the base-file comment in `09_medicaid_adjust.R`), but the file cannot tell which. See question 1.

## 2. How the state set is specified

`p3_switch_a(states, ...)` returns `function(p) -> p`:
- `states`: a character vector of two-letter postal codes (mapped to `GESTFIPS` through a fixed 50-state-plus-DC FIPS table in the code, tested against the values in the file), or the string `"all_expansion"` = every state with at least one ADULT-eligible person in the person file (42 jurisdictions in the current file, derived from the data at call time, not hard-coded). An empty set is an error. A listed state with no ADULT-eligible persons (TX, say) is an error ("nothing to repeal"), so a typo cannot silently be a no-op.
- The modifier sets `medicaid_chip_elig_rules` and `medicaid_chip_elig_hisim` to FALSE for the rows identified in section 1 (both, so the contract `rules implies hisim` holds), whether or not the person reports Medicaid (an expansion adult in a repeal state cannot keep eligibility by reporting). Nothing else changes: `PARENT`, children, SSI and `NONE` reporters keep their flags. `lawful_present`, `ptc_barred` and all income columns are untouched.
- The set actually used (FIPS and names) is returned as an attribute of the modifier and echoed in `score_policy()`'s `spec`/diagnostics, so every result carries its state list.

**What follows automatically from the model's existing rules** (no new code): a displaced adult is `elig_mcd` FALSE and `pub` FALSE, so the credit rule (`cm_single_ptc_base_elig`, `fm_ptc_eligibility`) applies: with `fpl_proj >= 100` (annual MAGI, CMS-mapped for marketplace enrollees), lawfully present, no affordable offer, they are credit-eligible (the 100-138% adults, plus the 138%+ ones above); below 100% FPL they get no credit (the coverage gap) but keep full-price marketplace and outside options. `mcd_credit_bar` (M4) no longer bars them because `elig_mcd` is FALSE.

## 3. Switch B: affected population, exemptions, what is not modeled

**What the statute does (secondary sources only; the enacted text needs a human primary-source check before any publication [unverified]).** The sources I can point to are the ones PE cites: P.L. 119-21 (`govinfo.gov/content/pkg/PLAW-119publ21/pdf/PLAW-119publ21.pdf`, PE's reference is page 242), the CMS Informational Bulletin of 8 December 2025 and 91 FR 33372 (2026-06-03, as cited in `medicaid_work_requirement_eligible.py`). The consensus note's reading is that the bar removes the PTC (and so CSR) only; CBO 61837 p. 6 supports the PTC bar, but, per the note's 2026-11-28 correction, the 61506 p. 4 citation does not cover sec. 71119, so that unsubsidized marketplace and off-exchange purchase stay open is an ASSUMPTION pending the statute check. I did not re-read either CBO document.

**PE's implementation [code], which I propose to mirror as the definition of the rule** (`parameters/gov/hhs/medicaid/eligibility/work_requirements/`, `variables/.../is_medicaid_work_requirement_applicable_adult.py`, `medicaid_work_requirement_eligible.py`):
- Applies from 2027-01-01 (`applies.yaml`: false before, true from 2027; the 2026 person file is built with the requirement OFF, so `pe_medicaid_eligible` does not already reflect it).
- Applicable adults: `medicaid_category` in `ADULT` or `SECTION_1115_MEC_ADULT`, age 19 to 64 (`age_range.yaml`: brackets 0: false, 19: true, 65: false).
- Meets the requirement if any of: 80 or more monthly activity hours (`monthly_hours_threshold.yaml`: 80), or monthly income of at least the federal minimum wage times 80 hours, or seasonal-worker income, or an exemption: enrolled at least half-time in school, pass-through eligible (the parent/caretaker pass-through), pregnant or postpartum, former foster-care youth under the age limit, American Indian/Alaska Native, Indian Health Service coverage, Medicare-eligible, a parent/guardian/caretaker of a disabled person, a fully disabled service-connected veteran, blind or disabled (SSI test), medically frail, in a treatment program, incarcerated or recently incarcerated, hospitalized, or long-distance medical travel; and a parent, guardian or caretaker of a dependent child aged 13 or under (`dependent_age_limit.yaml`: 13) is exempt (`meets_conditions = meets_base_requirement | has_eligible_dependent_child`).

**Proposed affected population in model terms.** `p3_switch_b(states, ...)` identifies the applicable adults exactly as Switch A identifies expansion adults (plus the `SECTION_1115_MEC_ADULT` category, which has no rows in the current file), then applies an observable exemption screen built from the person file, and marks as "denied" those who are applicable, not exempt, and do not meet the activity test. For the denied: `medicaid_chip_elig_hisim` and `_rules` FALSE and `ptc_barred` TRUE (the PTC bar; CSR follows the credit; the person remains `on_plan` and can buy unsubsidized, per the consensus). Available columns [data], and what each can stand in for:

| Test | Person-file columns | Quality |
|---|---|---|
| Age 19-64 | `A_AGE` | exact |
| Applicable adult | `pe_medicaid_category`, `pe_medicaid_eligible`, `GESTFIPS` | as Switch A |
| Activity: 80 hours a month | `A_USLHRS` (usual weekly hours; -4 to 99, many -1/-4 codes), `HRSWK`, `A_HRS1`, `WKSWORK`, `PEMLR` | annual survey, one reference week; monthly variation (the actual test is monthly, at application and at six-month renewals) is lost |
| Income at 80 x minimum wage | `WSAL_VAL`, `SEMP_VAL`, `PEARNVAL` (annual) | annual average, not monthly |
| Student half-time | `A_ENRLW`, `A_FTPT` | codebook not checked here [unverified]; coarse |
| Disabled / SSI | `PRDISFLG`, `PEDIS*`, `SSI_VAL`, `HEA`; PE `is_disabled` is built from `PRDISFLG == 1` (`06_taxes_eligibility.R:233`) | PE's own proxy |
| Medicare | `NOW_MCARE`, `pe_medicare_eligible` | good |
| Parent of a child 13 or under (or of a disabled dependent) | HIU/tax-unit members: `hiu_id`, `tu_id`, `dep_child`, `n_depx`, members' `A_AGE`, `PRDISFLG` | good for the child test (family structure is in the file); caretaker of a disabled non-child dependent weaker |
| Veteran, 100% service-connected disability | `NOW_VACARE`, `NOW_MIL` (coverage, not disability rating) | weak |
| AI/AN, IHS | `NOW_IHSFLG`, `PRDTRACE` | IHS coverage flag exists; race code coarse |
| Former foster youth | `foster_child` | weak (current foster child only) |
| Pregnant/postpartum, medically frail, treatment program, incarcerated, hospitalized, hardship | none | **not available** |

**Not modeled (to be stated in every result):** procedural disenrollment and paperwork churn (CBO's main loss channel, estimated outside HISIM2); monthly dynamics, look-back and six-month renewals; state timing options (earlier starts, good-faith extensions to 2028); the unobservable exemptions above; ex parte verification; the 13.25M reporters-only adults (question 1); interactions with SNAP/TANF work-requirement exemptions in the statute [unverified]; that CBO's stated numbers include people who never apply. The observable screen therefore yields a LOWER-BOUND-style subset of noncompliers (those who fail on observed hours and are not exempt); it is not CBO's 61837 estimate, and no calibration to CBO's number is proposed. A later separate knob (`extra_noncompliance`, a share of otherwise-compliant applicable adults who lose coverage for procedural reasons, drawn with a fixed seed) is the natural place for outside estimates; not part of this design.

## 4. Diagnostics added now (ECD exposure guardrail, committed with item 2)

`score_policy()$diagnostics$ecd_guardrail`: displaced ADULTS (base `pub` TRUE, scenario `pub` FALSE, age 19+) by count (millions and unweighted), the count and share in HIUs with `has_pubkid & offer1 & n_off >= 2` (where the dual-coverage alternative ECD1 is live), and the predicted ECD1 probability of those HIUs (weighted by the displaced adults; and over all such HIUs). The Phase 3 test will read it; it is reported but not a target.

## 5. Questions for the reviewer and the second reviewer

1. **Reporters-only adults.** Leave the 13.25M (2.74M in states without an adult group) untouched under Switch A (the model then understates the loss: some are expansion enrollees whose annual income is above 138%), or add an explicit sensitivity that displaces them in the repeal states? The file cannot identify which are expansion enrollees; my default would be "untouched, stated as a bound".
2. **Wisconsin and the state list.** Use the data-derived set (42 jurisdictions incl. WI) and fix the inconsistent `nonexp` list in `R/11_employer_offers.R:160` (it includes WI, which affects only the firm-cell grouping of the offer module)? Changing it would alter offer-module outputs, so I would NOT change it without your sign-off.
3. **Switch B and ESI/other coverage.** Medicaid-eligible adults who also hold employer coverage are held constant (07:21-25) and so are unaffected; confirm that is intended.
4. **Observable activity test.** `A_USLHRS` has negative codes for 'not in universe'/'no response' for many adults (the minimum in the ADULT group is -4; first quartile -1). Treat missing hours as zero hours (maximizes denials) or as not testable (no denial)? I propose "missing hours with positive earnings: use earnings; both missing: treated as not working", but flag this as a choice that moves the denied count.
5. **PTC bar scope for Switch B** is as decided (PTC and CSR only); confirm the bar attaches to the person denied, not to the tax unit or family.
6. **Verification before publication:** a human must check sec. 71119's text, the effective dates and exemptions, and each state's expansion status against primary sources.

## 6. Proposed implementation and tests (after your review)

- `R/17_switches.R`: `p3_state_fips()`, `p3_expansion_states(p)`, `p3_switch_a(states)`, `p3_switch_b(states, ...)`, `p3_compose(...)` (apply several modifiers in order), all pure functions of the person table returning a modified copy; unit tests in `tests/test_switches.R`: hand-built tiny person tables (a `PARENT` in a repeal state keeps eligibility, an `ADULT` in a repeal state loses both flags, the same `ADULT` in a non-repeal state keeps both, an expansion adult who reports Medicaid also loses `hisim`, Switch B sets `ptc_barred` only for denied, exempt parents of a child 13 or under are untouched, contract checks pass `build_scenario_state()`), plus structural checks on the real file (counts of identified rows equal the section 1 counts; no coverage outcome). No Medicaid-loss scenario is run until the Phase 3 protocol is pre-registered.
