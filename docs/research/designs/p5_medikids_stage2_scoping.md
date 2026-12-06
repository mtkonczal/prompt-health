# MediKids Stage 2 (young adults 19-25): scoping (2026-11-29)

Scoping only. No R was run, no code was edited. Target: D57 (PROGRESS_PLAN.md:409), Sen. Kim's MediKids Act S. 5037, Medicaid for everyone under 26, no income test. Stage 1 (children 0-18) is the kids switch (PROGRESS_PLAN.md:410). Stage 2 is NewPath.md:182, row E, "Do not promise for early 2027", which says nondependent 19-25 year olds on a parent's ESI are held constant (`03_singles_data.R:6-16`, `11_employer_offers.R:53`) and that Pass 2 is needed. Page numbers for the CBO references below are "not found" unless stated: the files I read are the repo's own spec and reading notes, which cite SAS file and line, not PDF page.

## 1. Who the 19-25 year olds are in the base file and the model

| Group | Where they sit | Modeled or held constant | Cite |
|---|---|---|---|
| Unmarried, living with a parent who heads or co-heads an HIU ("nondependent child") | Their own single-person HIU; `parent_hiu_id` records the parent HIU, `nondep_child` flag | Singles pass. If covered by ESI as a non-policyholder: HELD CONSTANT. Otherwise modeled as singles with no option to join the parent's plan | `base_file/R/03_hiu.R:83-89` (flag), `:16-17` (comment: "we record the parent's HIU so that is possible later"); `choice_model/R/03_singles_data.R:15-17`, held-constant rule `:105-110` |
| 19-25, unmarried, no parent present or parent not a head | Single HIU | Modeled as singles unless held constant by the generic rules (Medicare, other coverage, ESI as non-policyholder, ESI + Medicaid, disability Medicaid) | `03_singles_data.R:5-14,105-110` |
| 19-25, married (spouse pointer) | Member of a married HIU (`hiu_member_type` 2) | Family pass; held constant only by `fm_member_held_constant` (age 65+, Medicare, other, ESI from outside the home, disability Medicaid, age 19+ with ESI and Medicaid) | `03_hiu.R:77-80`; `07_family_data.R:17-22` |
| Age 18 and under | Dependent children (member type 3) | Stage 1 | HIU definition "under 19", `03_hiu.R:11-13`, member type `:77-80` |

Dependents in the HIU definition stop at age 18 (under 19, not married, a parent present). So nobody 19-25 is ever a dependent child member of a family HIU in our base file; they are either their own single HIU (nondependents, with the parent link recorded) or adults inside a married HIU.

Two held-constant rules differ, and the difference matters for Stage 2: singles hold constant ESI as a non-policyholder with no age limit, and the ESI + Medicaid dual hold has no age limit (`03_singles_data.R:107-109`); the family rule holds ESI + Medicaid only at age 19+ (`07_family_data.R:20`) and holds outside-home ESI via `cov_esi_out` (`:18`). `20_kids_switch.R:29-31` states the same difference. A nondependent child already on a parent's plan is therefore a held-constant SINGLE; they keep ESI and never see MediKids under today's code. That group is the Stage 2 problem.

## 2. Weighted counts

Not found in any committed output. Searching the `choice_model/output/*.md` files and PROGRESS_PLAN.md and NewPath.md for 19-25 or nondependent returns only design text and one unrelated table (`session15b_t7c_report.md:26`, an age line for a different quantity, not a count). The p5 kids count gate covers ages 0-18 only (PROGRESS_PLAN.md:410).

The R query that gives them (needs the base person file `cm_base_file(root)`, one R process, no model run), weighted by `wgt`, by `A_AGE` 19-25 and:
`nondep_child`; `hiu_size == 1`; `held_constant` by the single rule above (ESI as non-policyholder, ESI + Medicaid, Medicare, other, disability Medicaid); `cov_esi_adj`, `cov_medicaid_adj`, `cov_esi_out`; and `pe_medicaid_category`. The key cell is `nondep_child & cov_esi_adj == 1 & NOW_OWNGRP != 1` (on a parent's plan, held constant). Also tabulate `pe_immigration_status` (undocumented) and whether `parent_hiu_id` is non-missing. The existing count gate `choice_model/analysis/p5_kids_count_gate.R` (`age_max` accepted up to 25, `20_kids_switch.R:53`) could be pointed at `age_max = 25` to get eligible and newly eligible counts for 19-25, but the age loop would also pull in the 0-18 group unless the lower bound is added; I did not check this and it is a code change, so not done.

## 3. What CBO's HISIM2 does for nondependents

From the repo's spec `hisim2_spec/01_household_choice.md:38` (SAS refs `simulate_single_person_HIUs.sas:80-94`, `prep_for_simulated_hiu_file.sas:365-374`): nondependent children (ages 19-26 in the spec) can stay on a parent's ESI family plan or act alone. Each appears twice, once inside the parents' multiperson HIU and once as a single-person HIU. The single copy's weight is multiplied by `wgt_adj` = 1 minus the probability of being on the parents' family plan, so multiperson HIUs are simulated first. They are not in the primary marketplace unit (`market_ID_primary > 1`, `01_household_choice.md:40`, `prep_for_simulated_hiu_file.sas:377-394`). Their shifter is its own member type, "nondependent child on a family plan" (`01_household_choice.md:145-153`, `calc_U_ESI_Fpo_hiu2p.sas`), and the number of nondependents held constant per HIU is a macro parameter `&dim_HC` with value "not given" (`02_employer_variables.csv:806`). Age bound: the spec says 19-26; our base file uses 19-25 (`03_hiu.R:88`), consistent with the ACA age-26 rule noted at `03_hiu.R:16-17`. SYNTHESIS.md in `references/reading_notes/`: no nondependent treatment found (searched for nondependent, 19-25, parents). `hisim2_spec/03_base_file_inputs.csv:8`: NONDEP_CHILD is built from CPS parent pointers, "verify for the chosen year". Page numbers: not found (spec cites SAS file and line, the 2019 deck slide 13 for HIU definition).

## 4. Minimum build to let held-constant young adults choose among parent ESI, Medicaid, marketplace

Pass 2 as CBO does it, cut down. Everything here is code in the family model; I have not tried it.

1. Release the held-constant rule for nondependents on a parent's plan (`03_singles_data.R:107-109`): they become modeled, with observed parent-plan coverage as their base-year observed alternative.
2. Add each such nondependent as a member of the parent's family HIU (`07_family_data.R` member table, `parent_hiu_id` from `03_hiu.R:89`), with a new member type "nondependent on a family plan" and its own calibrated shifter, as in the spec (`01_household_choice.md:145-153`). The family type list is currently ESI, MCD, MKT, OFF, UN (`fm_types`); this adds one type and a cover code.
3. Keep their single-person copy and apply the `wgt_adj` weight (1 minus probability on the parents' plan), which needs a base-year estimate of P(on parent's plan) per nondependent (observed on-plan share by cell is available from the held-constant rows).
4. Marketplace tax unit: the nondependent is outside the primary marketplace unit, so their PTC is computed on their own income, not the parents' (`01_household_choice.md:40`). Our family code builds PTC at the HIU level; a separate unit for these members is a real change.
5. Medicaid eligibility for them under the new rule: the kids switch generalizes (age_max up to 25, `20_kids_switch.R:53`) but it flags held-constant rows without moving them (`:120-122`), so the alternatives and eligibility matrices for these members must be built, not just flagged.
6. Premium loop and ESI cost: an adult child moving off the parent's family plan changes plan composition and the employer premium pool; whether the family tier price moves with one fewer dependent is not found in the repo and is a risk, not a spec.
7. Calibration, tests, gates, the OFF identity (all new fields default OFF), then a count gate.

Order of magnitude: larger than T3d (new member type, new unit) and similar to a pass-2 build. I will not give a duration; the T3d experience (B did not converge, identification) says calibrating a new member type is where time goes.

## 5. Cheaper partial score: modeled singles 19-25 only

Use the existing singles pass. Make the new Medicaid rule apply to unmarried modeled 19-25 singles (those not held constant and not on a parent's plan) via the kids switch machinery with age up to 25 (`20_kids_switch.R:53`; Switch-style eligibility flip, MCD option available in `cm_alts`, `03_singles_data.R:24`). No new member type, no new unit.

Leaves out (each is a labeled gap, not a small one):
- held-constant nondependents on a parent's ESI (the group in row E): the main young-adult ESI-to-Medicaid crowd-out channel, and the group whose coverage shifts are most plausible in a no-income-test bill;
- 19-25 in married HIUs (family pass, requires a member-level eligibility flip in `fm_*`);
- 19-25 held constant for other reasons (ESI + Medicaid, other coverage, disability Medicaid, outside-home ESI);
- the employer and premium-pool effect of dependents leaving family plans.

Direction: for the modeled singles the effect should be an upper-bound style gain in Medicaid enrollment and a loss in marketplace/uninsured; the ESI effect is missing by construction. It is a partial score and would have to be labeled as excluding the held-constant ESI dependents, with their count (query in section 2) shown beside it.

## 6. Risks

- Counts unknown: the size of the held-constant on-parent-plan group has not been measured; it determines whether the partial score is worth publishing. Run the section 2 query first.
- Take-up: the bill auto-enrolls only at birth (PROGRESS_PLAN.md:409), so 19-25 enrollment is by application; the kids switch design has no explicit take-up and relies on base-calibrated MCD shifters (`20_kids_switch.R` header comment "No take-up argument by design"); extending that to a group with no Medicaid base history at these incomes (no income test) is an extrapolation of the shifter to income cells where it was never calibrated.
- Section 36B(c)(2)(D): eligibility without enrollment is not MEC (PROGRESS_PLAN.md:409); with no income test, marketplace PTC enrollees 19-25 could stay on the marketplace subsidy, a choice-set question for the singles pass.
- Immigration: bill covers undocumented and waives the bars (PROGRESS_PLAN.md:409); Stage 1 handled this with an arm; for 19-25 the undocumented share is higher in the singles data (count not found; query in section 2).
- Identification: a new member type in the family calibration repeats the T3d risk (an added shifter that the moments do not identify); pre-register the moments first (p4_t3d_results.md, B identification reading).
- Age bound mismatch: CBO 19-26 in the spec versus 19-25 here and the bill's under 26; harmless for the bill, but the nondependent definition would be re-checked against the CPS parent pointers (`03_base_file_inputs.csv:8`).
- Legal ambiguities in D57 stay reported both ways, not resolved.

## 7. Owner decisions needed

1. Partial score (singles 19-25 only, labeled) first, or wait for the pass-2 build? Recommendation: run the count query, then decide; do not publish a young-adult number without the held-constant group shown beside it.
2. If the build: approve the minimum build in section 4 as a pre-registered design (moments, criteria and arms written before any run, as in T3d).
3. Undocumented 19-25: include (bill) with a labeled alternative, as in Stage 1?
4. Take-up for adults 19-25: base-calibrated shifter (as Stage 1), or an explicit sensitivity bracket?
5. PTC interaction (36B(c)(2)(D)): score eligibility-without-enrollment as no MEC, as the bill says, for the marketplace comparison.
6. Whether the kids score and the young-adult score are reported together or separately (the kids ECD1 issue, D37a, is still open, and the Stage 1 kids score already has to bracket ECD1 ON/OFF per p4_t3d_results.md).

## 8. Counts, added 2026-11-29 (replaces "not found" in section 2)

Source: `choice_model/analysis/p5_medikids_stage2_counts.R`, log `choice_model/output/p5_medikids_stage2_counts_2026-11-29.log` (base file `data/processed/base_file/asec2026_persons_v4.rds`; weights `wgt`, persons, millions; counts only, no model). All 19-25 year olds: 9,926 rows, 31.17M persons of 348.96M. The base-file `nondep_child` flag (unmarried, a parent heads or co-heads an HIU) covers 18.94M.

**(a) HIU role** (M): nondependent in own single HIU 18.63; nondependent inside a multiperson HIU 0.32 (they head their own family, e.g. with a child); other single HIU 9.16; family-pass member (not nondependent) 3.06. Modeled vs held constant by the model's own rule (`p5_held_constant`): modeled 19.78, held 11.39. Held by reason (first match): ESI as non-policyholder (singles rule) 9.58, other coverage 0.66, Medicare 0.44, disability Medicaid 0.29, ESI + Medicaid 0.26, outside-home ESI (family rule) 0.16.

**(b) Coverage** (M, mutually exclusive in the stated priority): ESI policyholder 4.92; ESI non-policyholder on a parent's plan (nondependent) 8.05; ESI non-policyholder, other (spouse etc.) 2.14; Medicaid/CHIP 7.95; marketplace 2.01; off-marketplace nongroup 0.49; other 0.66; Medicare 0.44; uninsured 4.50. ESI and Medicaid both flagged: 0.93 (0.56 of them nondependents).

**(c) Already Medicaid/CHIP eligible:** by rules 8.02; only by HISIM reporters rule 2.42; not eligible 20.73. Of the not eligible: nondependents in own single HIU 12.74, other singles 5.96, family-pass 1.93, nondependents in multiperson HIUs 0.10. By coverage, the not eligible include 7.55 on a parent's plan, 4.72 ESI policyholders, 3.59 uninsured, 1.92 on another ESI dependent plan, 1.66 marketplace.

**(d) Immigration (PolicyEngine):** citizen 28.76; LPR 1.38; undocumented 1.03 (of which 1.00 not eligible). Undocumented 19-25 is small next to the 20.73 not eligible.

**(e) Cheap partial score (modeled singles 19-25):** COVERED 16.93M persons, of whom 9.16M are not already eligible (the newly eligible under an age-25 rule, before exclusions). LEFT OUT: held-constant singles 10.86M (9.54M of them not already eligible; 8.01M are nondependents on a parent's plan and 1.57M are on another person's ESI), nondependents in multiperson HIUs 0.32M (0.10M not eligible), other family-pass members 3.06M (1.93M not eligible).

**Reading.** The cheap partial would score 9.16M of the 20.73M not-yet-eligible 19-25 year olds (44%). It leaves out 11.57M (56%), of which 8.0M or more are nondependents on a parent's ESI, the group row E flags. The partial misses more than half of the new eligibility, and the missing part is mostly people with ESI to substitute away from. So the partial score would understate ESI-to-Medicaid movement by construction and cannot be presented as a young-adult score. Caveats: coverage flags are the base file's adjusted flags (overlaps resolved by the stated priority, `(b2)` shows the ESI + Medicaid overlap); the HISIM reporters-only 2.42M are counted eligible here as the kids switch does (`20_kids_switch.R`, `already`/`rep_only` split); the nondependent flag requires a parent who heads or co-heads an HIU, so 19-25s living with a parent outside that rule are in "other single".
