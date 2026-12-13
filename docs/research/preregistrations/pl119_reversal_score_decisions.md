# P.L. 119-21 reversal score: decisions (D28, D74, D85)

Registered December 12, 2026 for roadmap Step 5. No reversal run exists. Companion: `pl119_reversal_score_expectations.md`.

## Calibrations

- **L:** `v02_literature.R`, SHA-256 `88c95418fc8a4ec4e2fa5999baaa5ccd718b096d35a2c4ab70893e6491c87935`, β 58.0942 (D89), D87 code.
- **A:** β per `v02_anchored_2026.R` once locked (D85 definition). If A does not exist, L runs as the headline and the A column is marked absent.
- **Headline: L.** The comparators are CBO's 2034 and 2035 effects, long after enactment, which is the steady state L is built for (D84). The Medicaid pillars are eligibility changes, not price shocks; β moves only where losers go, and 71119 bars work-requirement losers from the credit, so L and A should differ little there. A's anchor is a year-one price response to the credit schedule, which is not the margin here.

## Scenarios

Each arm is a **reversal**: the reference is current law with the provision in force; the scenario removes it. Steady state on the 2026 base (premiums re-solved, offers on), provisions at full effect; CBO's year (2034 or 2035) is the comparison year. A projection to 2034 is reported if the switches are wired into `proj_inputs()` (Module behavior); otherwise the static result is the score and the population gap is stated.

| Arm | Provision repealed | Module |
|---|---|---|
| WR | §71119 work requirements, all expansion states | `p3_switch_b()` (exists; defaults as in D81) |
| RD | §71107 six-month redeterminations | `p3_switch_redeterm()` (build) |
| PT | §71115 provider-tax limits, backfill 0%, 50% (central), 75% | `p3_switch_state_fiscal()` (build) |
| MKT | §§71301 to 71305 together, and one at a time in CBO's order (71301, 71302, 71304, 71303) | 71301 exists (`27_pl119_ptc_bar.R`); 71302, 71303, 71304 build; 71305 not modeled |
| ALL | WR + RD + PT + MKT | composition, with interactions reported |

## Envelope (verified from repo files)

| Source | Item | Value | Location |
|---|---|---|---|
| CBO 61837 (Oct 2025), Medicaid chapter | uninsured 2034; deficit FY2025–34 | +7.5M; −$886.8B | `references/text_extracts/2025-10_61837_PL119-21_Medicaid_supplemental_estimate.txt` lines 38–40 |
| CBO 61837, §71119 | uninsured; deficit; Medicaid loss split | +5.3M; −$317.0B; 2.9M noncompliance + about 2.8M procedural | same, lines 242–263 |
| CBO 61837, §71107 | uninsured; deficit; 10% lose coverage, 30/70 ineligible/procedural | +0.7M; −$58.0B | same, lines 133–158 |
| CBO 61837, §71115 | Medicaid; uninsured; deficit | −2.4M; +1.1M; −$182.7B | same, lines 182–195 |
| CBO 61734 (Sep 2025), repeal §§71301–71305 | insured 2035; deficit FY2026–35 | +2.9M; +$271.9B | `references/reading_notes/2025-09_61734_selected_health_coverage_policies.md` (b), PDF pp. 8–11 |
| CBO 61734, sequential | 71301; 71302; 71304; 71303; 71305 (insured 2035) | +1.0M; +0.2M; +0.8M; +0.9M; under 0.1M | same |
| CBO 61506 (Aug 2025, Jan 2025 baseline) | uninsured 2034 by section | 71301 0.9M; 71302 0.3M; 71303 0.7M; 71304 0.4M; total 2.1M | `2025-08_61506_..._clarifications.txt` lines 60–160 |
| CBO medicaid-labor-supply-model `b363943` | implied uninsured share of losers, by FPL band | work requirement 0.86 to 0.98; eligibility ending 0.40 to 0.49 above 50% FPL, 0.93 below | `references/code_releases/medicaid_labor_supply_model_b363943/alternate_coverage_rates_values.csv` |

**UNVERIFIED, reported only:** Urban HIPSM (Mar 2026) expansion losses 4.9M to 10.1M in 2028 (work requirements 3.0M to 7.0M; redeterminations 2.0M to 3.1M), memo Part I §3, citation 60. It stays reported only unless the PDF is filed in `references/` with `MANIFEST.md` updated and a dated addendum is committed before this debate's first run. Filed after any run, it stays reported only.

61734 (August 2025 baseline) is the graded Marketplace comparator; 61506 (January 2025 baseline) is reported beside it.

## What is graded (L headline, A beside it)

1. **Work-requirement destination (WR):** among people who lose Medicaid to the work requirement in the reference, the share uninsured is at least 0.80 (memo; CBO's model implies 0.86 to 0.98). Procedural and noncompliance losers alike are barred from the credit by §71119 itself.
2. **Eligibility-ending destination:** an expansion-rollback run (`p3_switch_a`) reweighted to the FPL mix of CBO's bands, uninsured share 0.38 to 0.56 (memo). Below 50% FPL graded separately against 0.93.
3. **WR noncompliance count:** the screen-only loser count (`p3_switch_b(procedural_ratio = 0)`, people who fail the hours and earnings screen and are not exempt) within ±30% of CBO's 2.9M noncompliance losses (2.03M to 3.77M). The total with procedural losers is **reported, not graded**, against 5.3M uninsured: `procedural_ratio = 1` imposes CBO's roughly 1:1 procedural ratio, so the total is partly circular.
4. **MKT, §§71301 + 71302:** insured gain from repealing both within ±30% of CBO 61734's 1.2M (1.0M + 0.2M, sequential): 0.84M to 1.56M. §§71303, 71304 and the MKT total (2.9M) are reported.
5. RD and PT uninsured counts are **reported, not graded**: their size is set by parameters taken from CBO (10% churn, 30/70 split, 2.4M), so agreement would be circular. Their destinations are reported by cause.

**RD credit rule.** Central case: procedural redetermination losers remain Medicaid-eligible and are barred from the credit (§36B(c)(2)(B)); the 30% who are ineligible at redetermination may claim it under the usual rules. Sensitivity: procedural losers treated as credit-eligible.

Reported: Medicaid, Marketplace and ESI changes; federal cost by arm; interactions (ALL minus the sum of arms). No refitting; every miss gets a mechanism.

## Module behavior the score assumes (Step 6, default off, own tests)

- New switches are additive and default off. `p3_switch_b()` and `17_switches.R` defaults stay byte-identical, because the frozen D81 work-requirement forecasts depend on them.
- `p3_switch_redeterm(churn_rate = 0.10, procedural_share = 0.70, procedural_ptc = c("barred", "eligible"))` (barred is central); `p3_switch_state_fiscal(fed_cut_share, backfill_share, elig_cut_share = 0.30, rate_cut_share = 0.70)`.
- §71302: credit bar for lawfully present people below 100% FPL (deferred to Phase 4 by D80). §71303: a verification hassle cost on passive reenrollment, with its size set and documented before any MKT run. If that size is taken from CBO's own effect, the 71303 and 71304 pieces are reported, not graded. §71304: removal of the income-based SEP, modeled as an enrollment friction below 150% FPL.
- The reference years 2027 onward carry these provisions in `proj_inputs()`, not in `proj_align()` shifters.

## Addendum, December 12, 2026 (Step 6 G2: module definitions, before any reversal run)

Code: `choice_model/R/29_pl119_switches.R`, test `choice_model/tests/test_pl119_switches.R`. The original text above stands; this addendum fixes what it left open. No coverage outcome had been computed when it was written; the structural counts below are counts of people touched on the 2026 L person file.

- **§71303 and §71304 units.** `pl119_71303_cost` and `pl119_71304_friction` are annual costs in 2026 dollars per decision unit (single or HIU), on the same dollar scale as the premium in the utility, applied to the Marketplace alternatives of affected units. Default 0. Only the units are fixed here; the size is still fixed before any MKT run, and both are built in Wave 2 (`04_utility.R`, `08_family_utility.R`), not by a person-file modifier.
- **PT (§71115).** `fed_cut_share` is in people: millions who lose Medicaid at 0% state backfill, CBO's 2.4M. The loss at backfill b is 2.4M × (1 − b): 1.2M central (50%), 0.6M at 75%. The 30/70 eligibility and rate split is reported, not multiplied in, since the 2.4M is already the eligibility response. CBO's 2.4M already embeds CBO's own state-response assumptions, so under this people-based definition the 0% backfill arm reproduces CBO's 2.4M by construction, and the registered 50% central arm is half of CBO's count by definition. Neither is a test of the model. Losers are a fixed-seed draw of enrolled expansion adults and are not barred from the credit. PT is reported only.
- **RD (§71107).** Pool: enrolled applicable adults (Switch B's population), minus held-constant Medicaid+ESI duals. 10% of the pool's weighted mass loses eligibility; 70% of losers are procedural and barred from the credit (central), or not barred (sensitivity). On L: 1.03M lost, 0.72M procedural.
- **§71302 direction and target.** The model base already applies §71302 (the credit's income test is projected FPL of at least 100%), so the module is the repeal, used only in the scenario. Target: lawful noncitizens 64 or younger with a PolicyEngine Medicaid category but not eligible (the status test; no citizen in the file has a category without eligibility), not eligible on the model's rules or flag, credit income below 100% FPL. They become credit reporters (`mkt_sub_adj`, with `fpl_proj_mkt` set to the unit's own FPL so projected income and shifter cells do not move). Excluded and counted: units with an employer offer (the reporter route skips the firewall, which §71302 does not), families with a CMS projected income, and families whose head is at or above 100% FPL. On L: 0.18M status-ineligible below 100% FPL, 0.12M targeted. That caps the §71302 piece below CBO's 0.2M, so the graded §§71301 + 71302 total leans further toward a miss low. A score with this modifier alone needs `force_full = TRUE` (the fast path does not see `mkt_sub_adj`).
- **ALL composer (flag 8).** Each arm selects on the same person file. Each cell takes the value from the first arm, in the stated order, that changed it, so the outcome is the union of restrictions and does not depend on the order. Each changed person is attributed to their first cause. The order is WR, RD, PT, then the MKT provisions in CBO's order. The overlap in people touched (the union against the sum of the arms' own counts) is reported; coverage interactions stay as registered (ALL minus the sum of arms). `p3_compose` is unchanged for D81.

## Addendum (December 12, 2026): sources filed

Urban's March 2026 report is now filed (`references/external/urban_obbba_medicaid_2026-03/2026-03_Urban_Projected_reductions_Medicaid_expansion_work_requirements_redeterminations.pdf`; MANIFEST section "Step 5 preregistration sources", commit `d99f9ce`). Under the rule above, this addendum takes effect only if committed before this debate's first run; if any reversal run precedes its commit, the items below stay reported only. The text above is not changed.

**Correction: what Urban measures.** Urban's 4.9M to 10.1M, 2.0M to 3.1M and 3.0M to 7.0M are **drops in average monthly Medicaid expansion enrollment in 2028** (PDF pp. 5 to 7, p. 39), not uninsured counts, and the work-requirement range is incremental to six-month redeterminations. The text above called them "expansion losses", which is right, but they must not be compared with the model's uninsured change.

**Commensurate model quantity.** The change in Medicaid/CHIP enrollment (persons, weighted) among enrolled expansion adults, reference (provisions in force) minus repeal, on the 2026 base at full effect. The population and year gap (2026 base against Urban's 2028) is stated beside each comparison.

**Both Urban comparisons stay reported only, not graded:**
- **WR + RD combined:** Medicaid enrollment drop from the work requirement and redeterminations together (the ALL composer restricted to WR and RD), beside 4.9M to 10.1M.
- **WR incremental to RD:** (WR + RD) minus RD alone, beside 3.0M to 7.0M.

The model's Medicaid drops are set mechanically by the switches: WR is the screen-only count times 2 by construction (`procedural_ratio = 1`), and RD is CBO's 10% churn. The only behavioral part is the screen-only noncompliance count, already graded against CBO's 2.9M (item 3). The registered text called Urban context only, with no criterion, so filing it adds no graded item.

**Also reported:** RD alone against 2.0M to 3.1M. Its size is set by CBO's 10% churn parameter, and the Step 6 G2 addendum already records 1.03M on L, below Urban's floor before any run. A grade known in advance is not a test; the gap is a statement about CBO's and Urban's different redetermination assumptions.

## Addendum, December 12, 2026 (Step 6 Wave 2: code-error correction, gainers' base offer value)

A code correction, not a change of design; written before any reversal run. The text above stands.

**The error.** Under two-way offers, `eo_scenario()` (`R/11_employer_offers.R`) takes a potential gainer's BASE offer value from `gain$base` whenever `offer_gain_dw` is not "holders" or synthetic firms are on; with `gain$base` empty it uses the scenario universe. `score_policy()` (`R/16_scenario.R`) filled `gain$base` only when `offer_gain_dw` was not "holders" (and, after G4 and G5, for the public option and mBk). L and A keep "holders" but set synthetic firms, so in an eligibility scenario a gainer's base value came from the scenario world, which already carries the eligibility change. The gainer's own change in offer value then omitted the direct effect of the change, unlike the holders', whose base comes from the base world. This is the same class of error as the G4 gainer fix.

**The fix.** `score_policy()` builds the base-world universe (base person file, base calibration state) whenever `eo_scenario()` reads it (`p2_gain_reads_base()`, `p2_gain_base()`). Schedule-only scores are unchanged (the scenario universe is the base world). Test: `choice_model/tests/test_step6_wave2.R`, part 3, which runs the real `eo_scenario()` to the premium solve and fails on the old behavior.

**Before and after (exploratory, D74).** L, 2026 base, current-law schedule, fixed base premium factors, `score_policy()` stopped at the first premium solve. Offer values and counts only; no coverage, cost or take-up outcome was computed. Gainers: 13,647 rows (35.78M persons by CPS weight). After minus before is the gainer's base offer value from the base world minus the old value from the scenario universe (`choice_model/output/step6_w2/B_before_after.log`).

| Arm | Gainers in units whose eligibility changed | Base value moved by more than $1 | Among moved: weighted mean (mean absolute), dollars | All gainers: weighted mean, dollars |
|---|---|---|---|---|
| WR, `p3_switch_b()` defaults | 816 rows (2.157M) | 484 rows (1.245M) | −124 (376) | −4.31 |
| RD, `p3_switch_redeterm()` defaults | 145 rows (0.389M) | 91 rows (0.234M) | −262 (640) | −1.72 |

No gainer outside a changed unit moved.

**Earlier results.** Any earlier reported L or A result that combined an eligibility modifier with two-way offers would move; such results are to be reported old and new side by side later, not rerun or edited here. None is known among the frozen results: the D81 forecasts (`choice_model/validation_v2/predict_2027.R`) use no offer response.

**Also corrected in Wave 2 (same file, before any run).** (1) `score_policy()` now stops a modifier marked `needs_force_full` (the §71302 repeal) unless `force_full = TRUE`. (2) `build_scenario_state()` counts as changed the HIUs whose credit rule changes with no member flag change; with the §71302 repeal alone the old code kept the base families, so the family targets (11 HIUs on L) had no effect. (3) The §71302 repeal is available in the projection (`pl119_71302_repeal_from`, applied in `proj_inputs()` after the FPL indexing). §71303 and §71304 are not built: their sizes, and the §71303 affected population, are still open for the owner.
