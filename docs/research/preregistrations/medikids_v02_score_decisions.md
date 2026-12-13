# MediKids score, v0.2: decisions (D28, D74, D85)

Registered December 12, 2026 for roadmap Step 5. The v0.1.10 registrations (`p5_medikids_stage1_prereg.md`, `p5_medikids_stage2_prereg.md` and addenda; D57 to D61) stay as written. Companion: `medikids_v02_score_expectations.md`.

## Calibrations

- **L:** `v02_literature.R`, SHA-256 `88c95418fc8a4ec4e2fa5999baaa5ccd718b096d35a2c4ab70893e6491c87935`, β 58.0942 (D89), D87 code. L already carries `regularize_shifters = TRUE` and `fam_ecd_shifter = TRUE`.
- **A:** β per `v02_anchored_2026.R` once locked (D85). If A does not exist, L runs and the A column is marked absent.
- **Headline: L.** MediKids is a permanent eligibility change scored at full effect, and its key margins (crowd-out of ESI and parent's-plan coverage) are not the nongroup year-one price response A is anchored on (D84). A is reported beside every number.

## Policy and scenarios

S. 5037 as written (D57): a Medicaid group with no income test, immigration status irrelevant, five-year bar waived, cost sharing exempt through age 25, PTC kept unless enrolled (`credit = "enrolled_only"`), 100% FMAP for the newly eligible (P2). CY steady state on the 2026 base (`asec2026_persons_v6_areas.rds`), current-law credits, premiums re-solved, **employer offers on** (v0.1.10 ran offers off).

| Arm | Ages | Modules | Role |
|---|---|---|---|
| K18 | 0–18 | `p5_medikids(age_lt = 19)`, mBk family alternative | graded |
| K25 | 0–25 | K18 plus Route S (`stage2 = TRUE`, `sg_par`) and the mBk correction, as in the Stage 2 prereg section 2 | graded |
| Bracket | both | newly eligible Medicaid taste: `base_cell` (headline), `donor_cell`, `neutral` | reported beside every number |

`anchored_decay` is not used (memo Workstream D: retired once regularized shifters are active).

## Envelope

**Verified (repo):** AEI/CBO HISIM2 2015 calibrated take-up, Medicaid children 90.2%, CHIP 48.5% (`references/medicaid_chip_takeup_sources.md` line 10; `model_docs/55498_AEI_presentation_2019-07.pdf` p. 27). MEPS-IC EE+1 ratios 0.653 (contribution) and 0.681 (premium) (`choice_model/R/00_params.R` lines 582–586, citing MEPS-IC tables). No CBO, Urban or RAND score of MediKids is in `references/`.

**UNVERIFIED, reported only** (memo Part I §3, citations 44 to 46, 65 to 68; not in `references/`, and the v0.1.10 Stage 1 results already noted no crowd-out literature is on file). These stay reported only unless filed in `references/` with `MANIFEST.md` updated and a dated addendum committed before this debate's first run; filed after any run, they stay reported only:
- Child crowd-out 25% to 55% (Gruber and Simon 2008, up to 60%, on public expansions for children). Frean, Gruber and Sommers (2017), which the memo cites beside it, studies ACA coverage of adults and does not supply a child crowd-out estimate.
- KFF/MACPAC: 37% to 39% of children on Medicaid; 8.3% of children with special health care needs dual private and Medicaid.
- Urban HIPSM 2026 young-adult coverage profiles.
- To verify: file the papers and MACStats (Feb 2026) in `references/`.

## What is graded (L headline, A beside it)

1. **Child crowd-out, all newly eligible children, K18: status PENDING OWNER RULING (fail or not applicable).** CO_priv = 1 − (−ΔUN)/ΔMCD against the memo's 25% to 55%. For a universal program this is an expected miss by arithmetic (0.8 to 0.9): nearly all newly eligible children already have private coverage. Reported, with the arithmetic, whatever the ruling.
2. **Child crowd-out, newly eligible children at 200% to 300% FPL, K18:** the same statistic against 25% to 55%, the income range closest to the CHIP-era expansions the band comes from. **Reported only** unless the band's sources are filed in `references/` (MANIFEST updated) and a dated addendum is committed before this debate's first run; then graded.
3. **Parent ESI spillover stability:** parents' ESI change in K18 moves by less than 10% when `esi_ee1_contrib_ratio` and `esi_ee1_prem_ratio` are swapped (0.653 and 0.681) (memo criterion; the 10% tolerance is proposed).
4. **Dual-child wraparound cost:** reported at 0.15, 0.25 (central) and 0.35 of per-child Medicaid cost; not graded.
5. Reported: uninsured, Medicaid, dual, ESI, parent's-plan, Marketplace changes by age group and FPL band; take-up beside 90.2% and 48.5%; federal cost (P2) under the bracket.

No refitting; the taste bracket is fixed now and no arm is promoted after results. A miss gets a mechanism.

## Module behavior the score assumes (Step 6, default off, own tests)

- mBk (`21_kids_family_alt.R`) and Route S (`21_nondep_par.R`, `22_nondep_par_scenario.R`) run under the 2021 log utility with employer offers on. Neither has been tested on the v0.2 config.
- The D87 gate (`fam_pub_dominance`) is applied to the mBk variants as to every other family-state constructor, with a scan test as in the D86 Addendum.
- `fam_ecd_shifter` and Route S run through `run_projection.R` for 2026 to 2036 if a cost window is reported.
- The wraparound share is a ledger parameter, default 0.25, with its own test.

## Addendum (December 12, 2026): sources filed

Of the sources this file cites as unverified, only the Urban young-adult brief (memo citation 68) is now filed: Haley et al., Sep 2026 (`references/external/urban_young_adults_2026-09/2026-09_Urban_Haley_etal_Up_to_2.3M_young_adults_lose_Medicaid_OBBBA.pdf`, PDF p. 3: 4.9M ages 19 to 24 with expansion coverage in 2028 without OBBBA, a 22% to 48% drop under it). It concerns OBBBA losses, not a MediKids comparator, and this file registered no number from it, so nothing moves to graded; it is context for the K25 baseline only. The crowd-out literature (Gruber and Simon 2008), KFF and MACPAC were **not** filed. Items 1 and 2 (crowd-out, all newly eligible and 200% to 300% FPL) therefore stay reported only, with item 1's status still pending an owner ruling. The text above is not changed.

## Addendum, December 12, 2026 (Step 6 G5: evaluator built; exploratory results seen; freeze rule)

**Evaluator, not fallback.** The mBk offer evaluator was built and passed its tests (`choice_model/tests/test_medikids_v02.R`, log `choice_model/output/step6_g5/test_medikids_v02_run2.log`), so the preregistered fallback (lift the mBk refusal only with offers off) was not triggered. K18 runs with employer offers on and two-way offers, as registered above.

**Code facts found during the build (no parameter changed).**
1. mBk did not build on L. Under regularized shifters the k variant's type counts lacked the `MCD_elig` and `MCD_rep` types, and `fm_apply_shifters()` stopped. The k variant now counts them as the scenario state does (`21_kids_family_alt.R`). Without the split (d72, s14) the call is unchanged.
2. The taste bracket did not work on L. With split shifters there is no `MCD` cell or delta, so `new_mcd_rule = "neutral"` changed nothing for singles or families, and `"donor_cell"` changed nothing for singles and would have failed for families. Both now act on the split types (`16_scenario.R`): neutral removes the newly eligible members' `MCD_elig` (or `MCD_rep`) shifter, including its segment term; donor_cell gives them the donor cell's `MCD_elig` delta, with donor keys taken from the `MCD_elig` cells. This is the registered meaning of the bracket, implemented for the first time on L. A newly eligible reporter-only member has no donor rule and is refused under donor_cell. `anchored_decay` is refused under the split (not used, per this file).
3. Gainers' base offer value. Under two-way offers on L, `eo_scenario()` takes gainers' base offer value from the scenario universe, which for an eligibility change already carries the program. For mBk runs `score_policy()` now takes it from the base-world universe, as holders' base value comes from the base state. Other eligibility scenarios on L keep the old convention; that is stated as an open item, not changed here.

**Disclosure.** The following were seen before any MediKids v0.2 score, all from the routine test at base premium factors with synthetic offer drops (calibration L, K18, `base_cell`, λ = 0.1): 9,020 k-eligible HIUs (unweighted rows), 16,847 HIUs without a newly eligible child, 163 gated (D87) k-eligible HIUs, 2,402 k-eligible HIUs with a potential offer gainer. The test asserts only that the k variant carries mass, that offer values with mBk differ from offer values without it, and that gainers' base offer values differ between the base-world and scenario universes; it prints no take-up, crowd-out, coverage change, offer value, offer drop or cost. L's resolved `ledger_dual_cost_share` is 0.25. No full `score_policy` run with mBk has been made.

**Freeze rule.** No parameter, unit, design, tolerance, threshold, arm or bracket definition is set or changed after these runs, except to correct a code error against the text above. Each correction gets its own dated addendum with results before and after. The three code facts above were found and fixed before any MediKids v0.2 score and are disclosed here, not ruled on. An owner ruling on the open item (graded item 1's status) comes after these runs and is recorded in its own dated addendum.
