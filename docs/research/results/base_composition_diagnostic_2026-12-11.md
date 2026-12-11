# Base composition diagnostic: 400%+ excess, family reassignment and baseline mix (exploratory, D74)

December 11, 2026. **Exploratory.** This is not preregistered, and nothing here may be used to change parameters. It serves the finish-line item "methods and validation note." The locked config (`9ce8923c...d079`) is unchanged, and no model code changed.

**Stop rule (met).** (1) The 400%+ excess attributed by stage; (2) the ~2.8M labeled-Marketplace family members assigned Medicaid or uninsured, broken down by assignment rule with a verdict for each; (3) baseline mix tables.

**Run.** `choice_model/validation_v2/07_explore_base_composition.R`, one process, 109 seconds, exit 0. 2025 base: `settings_2025()`, calibrated on enhanced. 2026 base: locked config, calibrated on `current_law_2026`. Reproduction checks passed: 21.624M labeled under-65 Marketplace and 16.8718M modeled for 2025 (equal to `tier2_backcast_1_addendum1.csv`); 14.634M modeled for 2026. The family observed alternative was recomputed and matches the model's in every HIU. Curated tables: `results/validation_v2/exploratory/base_composition_*.csv`.

## Answer

- **The 400%+ excess is mostly in the base file, before the model touches it.** On projected income, CPS Marketplace reporters already have 12.4% (2025) and 12.2% (2026) above 400% FPL, against OEP's 7.0% and 4.9%. Observed-choice rules and calibration add only 1.9 pp (2025) and 1.3 pp (2026).
- **The scorecard's 16.7% is the enhanced arm, not the baseline.** The 2026 current-law baseline is 13.5%. Moving to enhanced credits adds 3.2 pp. Of P1's 9.5 pp gap against CMS PY2024, about 5.0 pp is the labeled file, 1.3 pp is the model's base stages and 3.2 pp is the enhanced-arm response.
- **Three-quarters of the ~2.8M family reassignment is public-eligible members.** In 2025, 2.11M of the 2.81M are public-eligible, and no family alternative can put a public-eligible member on a Marketplace plan. Most are children who are still labeled Marketplace because the 2025 build skips the Medicaid adjustment that the 2026 build applies.
- **One possible bug, confirmed by an independent reviewer.** In 2025, 0.83M Medicaid-eligible Marketplace reporters in 175 HIUs are assigned uninsured by a tie at zero. This moves Medicaid and uninsured calibration targets. It does not change the Marketplace mass. It is not fixed.

## 1. Where the 400%+ excess enters

Shares are at fpl > 400. OEP shares are over the eight known FPL bands. The model universe is under 65.

| Stage (projected FPL) | 2025 base | 2026 base |
|---|---|---|
| S0 CPS-labeled under-65 Marketplace, person file | 12.44% | 12.24% |
| S1 labeled and modeled (held-constant people dropped) | 12.66% | 12.51% |
| S2 labeled and model-observed Marketplace | 14.02% | 12.85% |
| S3 modeled baseline Marketplace mass | 14.37% | 13.50% |
| Enhanced arm (scorecard P1) | not run | 16.74% |
| OEP, base year | 6.99% | 4.85% |
| CMS PY2024 | 7.28% | 7.28% |

| Step (pp, projected FPL) | 2025 vs OEP 2025 | 2026 vs OEP 2026 |
|---|---|---|
| S0 minus OEP (base file) | +5.45 | +7.39 |
| S1 minus S0 (held constant) | +0.23 | +0.27 |
| S2 minus S1 (observed-choice rules) | +1.36 | +0.34 |
| S3 minus S2 (calibration) | +0.35 | +0.65 |
| **S3 minus OEP** | **+7.38** | **+8.65** |

- **The income concept matters more than any model stage.** On annual income, the labeled stock has 31.9% (2025) and 29.6% (2026) above 400%. The file's projected income (`fpl_proj_mkt`) cuts that to about 12%, still 1.8 to 2.5 times OEP. OEP measures projected income at application, so the projected rows are the comparison. Why the projected stock still has excess high-income mass was not traced.
- **Band shape, 2025.** OEP, S0 and S3 put 46.6%, 39.0% and 31.8% at 100–150% FPL, and 3.9%, 6.9% and 9.8% above 500%. The base file has too few low-income enrollees, and the model stages shift further toward the top.
- **2026 current law.** Labeled people supply little of the modeled 400%+ mass: 5.2% of their modeled mass is above 400%, against 24.8% for unlabeled people. This is consistent with calibration replacing labeled high-income enrollees with unlabeled ones inside the same cells under current law (not traced person by person).

## 2. The ~2.8M labeled-Marketplace family members assigned elsewhere

Every labeled family member not observed Marketplace is placed in exactly one rule, evaluated in order. Rules R3 (not lawfully present), R5 (no eligible Marketplace alternative) and R6 (residual) are empty in both bases. The base file moves unlawful Marketplace reporters to off-market (`base_file/R/11_marketplace_adjust.R:71`).

**2025 base, millions (unweighted n in parentheses)**

| Rule | Medicaid | Uninsured | Employer | Off-exchange | Verdict |
|---|---|---|---|---|---|
| R1 reports employer or Medicaid | 0.450 (192) | 0 | 0.776 (318) | 0 | Intended |
| R2 public-eligible, matched to a real alternative | 1.129 (536) | 0.153 (64) | 0.166 (74) | 0 | Intended (documented limitation) |
| R2 public-eligible, zero-score tie to UN | 0 | 0.828 (394) | 0 | 0 | **Possible bug** |
| R4a mixed household, other alternative wins outright | 0 | 0.101 (42) | 0.121 (50) | 0.053 (26) | Intended |
| R4b mixed household, tie to earlier alternative | 0 | 0.150 (53) | 0 | 0 | Intended (documented tie rule) |
| **Total** | **1.579** | **1.233** | **1.063** | **0.053** | |

**2026 base.** Medicaid 0.664M (R1 0.404, R2 0.261); uninsured 0.195M (R2 0.042, including the zero-score tie 0.038M in 19 HIUs; R4a 0.153); employer 0.577M; off-exchange 0.090M.

**Rules and evidence.**
- **R1, intended.** A member's observed type follows the priority employer, Medicaid, Marketplace, outside (`choice_model/R/07_family_data.R:120-122`). Singles use the same priority (`R/03_singles_data.R:153-158`).
- **R2 matched, intended.** `pub` is `medicaid_chip_elig_hisim` (`07_family_data.R:42`). Every Marketplace, off-exchange and SM alternative gives a public-eligible member public coverage (`R/08_family_utility.R:13-14, 57-59`). This is CBO's family structure and is documented as a known limitation (`p3_pubchild_design.md:28-30`, `p2_design.md:143`). All R2 members are rules-eligible (`medicaid_chip_elig_rules` TRUE).
- **R2 zero-score tie, possible bug.** A public-eligible Marketplace reporter gets observed type OFF, because `on_plan = lawful & !pub` (`07_family_data.R:53, 122`). No alternative can match OFF for a public-eligible member. In an HIU where every member is like this, every alternative scores 0, and `max.col(ties.method = "first")` picks UN (`R/09_family_calibrate.R:40`). The same family with one non-public-eligible Marketplace reporter is matched to mB, which puts these members on Medicaid. The documented tie rule (`09_family_calibrate.R:22-23`, "simpler first") covers ties between alternatives that match something, not an all-zero score.
- **R4a, intended.** Each HIU is matched to one alternative by person weight (`09_family_calibrate.R:35-40`). When other members' observed types outweigh one Marketplace reporter, a non-Marketplace alternative wins.
- **R4b, intended.** Exact ties go to the earlier alternative, as documented (`09_family_calibrate.R:22-23`). UN and PUB precede mB in `fm_alts` (`08_family_utility.R:38-39`), so ties always break away from the Marketplace. The typical case is two members of equal weight, one Marketplace and one uninsured (0.098M).

**Independent review of the possible bug (Opus, adversarial).** Verdict: not refuted.
- Recount: 175 HIUs, all observed UN. Every one of their 399 members is public-eligible with observed type OFF. The 394 labeled members total 0.828M. No Marketplace alternative is available because `n_on` = 0.
- The same tie (UN against PUB) also catches 0.056M public-eligible reporters in 14 mixed HIUs with uninsured members. They are inside the R2 matched row above. This figure comes from the reviewer's recount and is not in the curated CSV.
- In 2026 the tie also catches 0.025M lawful off-exchange reporters. Off-exchange dominance removes their off-exchange alternatives, and every alternative then scores 0. This contradicts the comment at `08_family_utility.R:270-273` that such HIUs are matched to a Marketplace alternative.
- **Consequence.** Calibration targets are member type counts under the observed alternative (`09_family_calibrate.R:210-213`). Choosing UN instead of PUB moves about 0.83M (2025) and 0.04M (2026) from the family Medicaid target to uninsured. Marketplace mass does not change, because these members cannot be on the Marketplace under any alternative. The reviewer did not quantify a second-order effect on scenario responses through the Medicaid shifter.
- DECISIONS.md has no ruling on this behavior.

**Why 2025 is so much larger than 2026.** Labeled-Marketplace family members who are public-eligible total 2.83M in 2025 and 0.74M in 2026. In the person file, among lawful ones who report neither employer nor Medicaid coverage, 1.61M are children in 2025 and none in 2026. The 2026 build's Medicaid adjustment replaces nongroup coverage with imputed Medicaid for eligible people (`base_file/R/09_medicaid_adjust.R:25-27`). The 2025 build skips that adjustment because CBO 62539 lacks the controls it needs (`base_file/build_2025_v6.R:67-72`). So the 2025 file keeps CHIP-eligible children labeled Marketplace, and the family alternatives then move them to Medicaid. This is an input difference between the two bases, not a model rule.

**Singles are treated differently (design question, not a bug).** A public-eligible single who reports Marketplace coverage is observed Marketplace and can choose it (`03_singles_data.R:132, 155`; `R/04_utility.R:178-179`). In 2025, 1.52M such singles are observed Marketplace, with 0.47M of modeled Marketplace mass. A public-eligible family member can never be on a Marketplace plan. The limitation is documented but has no ruling.

**What this means for the 3.93M gap.** At least 2.11M of the 2025 gap is people that no family alternative can place on the Marketplace. Fixing the tie would move 0.83M from uninsured to Medicaid in the observed baseline. It would not close the Marketplace gap.

## 3. Baseline mix against OEP

S0 is the labeled stock, including held-constant people. S3 is modeled Marketplace mass (modeled people only). OEP shares are under 65.

| Dimension | 2025 S0 | 2025 S3 | OEP 2025 | 2026 S0 | 2026 S3 | OEP 2026 |
|---|---|---|---|---|---|---|
| Expansion-state share | 63.7 | 53.8 | 47.2 | 52.9 | 45.4 | 46.1 |
| HealthCare.gov share | 58.4 | 63.9 | 70.5 | 62.9 | 67.2 | 68.2 |
| State mix, sum of absolute gaps (pp) | 37.3 | 23.0 | | 23.1 | 20.4 | |
| Largest state gap (pp) | FL −7.6 | FL −5.6 | | NY +3.6 | TX +2.5 | |
| Age 0–17 | 18.2 | 11.7 | 10.7 | 12.4 | 12.9 | 11.7 |
| Age 18–25 | 13.6 | 15.0 | 11.1 | 14.0 | 15.2 | 10.8 |
| Age 26–34 | 14.6 | 17.5 | 17.0 | 16.1 | 17.7 | 16.3 |
| Age 35–44 | 15.4 | 16.3 | 19.3 | 16.8 | 15.8 | 19.7 |
| Age 45–54 | 15.7 | 16.7 | 18.9 | 16.6 | 16.4 | 18.7 |
| Age 55–64 | 22.5 | 22.8 | 23.0 | 24.1 | 22.0 | 22.8 |

- The 47.2% CMS expansion share in `phase2_structural_verification.md:37` reproduces from OEP 2025 under 65 (47.23%), using the ten non-expansion states in `base_file/R/11_marketplace_adjust.R:81`.
- **2025.** The labeled file is heavy in expansion and state-based-exchange states (Florida −7.6 pp, Texas −4.2 pp, New York +4.7 pp). The model's base stages move about 60% of the way back on expansion share.
- **2026.** The modeled stock matches OEP on expansion share and platform within about 1 pp.
- **Age, both bases.** The modeled stock is too young: about 4 pp too many people aged 18–25 and 5 to 6 pp too few aged 35–54. The 55–64 share is close.
- OEP reports only HC.gov and SBE. Illinois moved to SBE in 2026, so each base uses its own year's platform map.

## Not inferred

- No sampling uncertainty was computed.
- Why projected-income Marketplace reporters still have 1.8 to 2.5 times OEP's share above 400% was not traced. It is a base-file question (the income projection and the D79 relabeling), outside this stop rule.
- 2025 and 2026 OEP count plan selections. CMS PY2024 is an effectuated stock, and the 2026 base compared with PY2024 is cross-vintage.
- v0.1.10 was not run. It shares the 2025 base and the family observed-choice code, so the family findings should carry over, but this was not checked.
