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
