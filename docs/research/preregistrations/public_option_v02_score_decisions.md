# Public option score, v0.2: decisions (D28, D74, D78, D85)

Registered December 12, 2026 for roadmap Step 5. Supersedes nothing: the v0.1.10 registration (`docs/research/decisions/public_option_score_decisions.md`, `public_option_score_expectations.md`, December 8) stays as written. Companion: `public_option_v02_score_expectations.md`.

## Calibrations

- **L:** `v02_literature.R`, SHA-256 `88c95418fc8a4ec4e2fa5999baaa5ccd718b096d35a2c4ab70893e6491c87935`, β 58.0942 (D89), D87 code.
- **A:** β per `v02_anchored_2026.R` once locked (D85). If A does not exist, L runs and the A column is marked absent.
- **Headline: L.** Urban and RAND report equilibrium effects of a permanent plan, which is L's steady-state scope (D84). The public plan also enters with a three-year ramp, so year-one response is handled by the ramp, not by β.

## Policy and scenarios

Design carried from the v0.1.10 rulings (`public_option_design_rulings.md`): sold in every rating area on and off exchange, bronze/silver/gold, providers must participate, full risk adjustment, self-financing from premiums, drugs at 0.95 of commercial, loads 8% public and 17% private, utilization 1.05, λ 0.25 (0.5 sensitivity), private price response ρ 0.25, current-law benchmark statute, start January 2028. Pairing: **current-law credits** (memo criterion), with the enhanced pairing reported.

| Arm | Access | Payment rates | Graded? |
|---|---|---|---|
| NG125 (headline) | nongroup only | hospital 125%, physician 110% of Medicare | yes |
| NG100 | nongroup only | 100% / 100% | yes, coverage only |
| EO125 | nongroup plus small employers (`po_employer_access = "small_group"`); `"all_firms"` as a sensitivity | 125% / 110%, priced off small-group ratios | reported |

- **Score year and dollars:** a static steady state on the 2026 base, read as the program's third year (ramp complete); premiums re-solved, offers on. Dollars are **2026 dollars**. Ramp years 1 and 2 reported. Federal cost uses the v0.1.10 **bound** definition (ESI-decline exclusion gain among unchanged offers and the Medicaid line removed), convention beside it.

## Envelope

**Verified (repo):** CBO 57020 (Apr 2021) has no coverage or budget estimate. It says a low-premium public option "would have the largest effect on the uninsured rate of people" above 400% FPL and "only a limited effect" on subsidy-eligible uninsured below 400% (`references/reading_notes/57020_public_option_nongroup_2021.md`, PDF pp. 7, 34). Provider ratios: `choice_model/data/provider_price_ratios.csv` (Hanson et al. 2024, Marketplace blended hospital 1.91, professional 1.22; small-group blended hospital 2.42, professional 1.31; CBO 57422 commercial 2.23 and 1.29). The Hanson PDF itself is not in `references/`. Benchmark premium index: `references/baselines/2026-07_62539_federal_subsidies_2026-2036_data.xlsx`, sheet `Figure 18`, column "Average benchmark premium in the marketplaces" (annual percent change), rows 15 to 20 (2021 to 2026).

**UNVERIFIED, reported only** (memo Part I §3, citations 17, 21, 22; no PDF in `references/`). These stay reported only unless filed in `references/` with `MANIFEST.md` updated and a dated addendum committed before this debate's first run; filed after any run, they stay reported only:
- Urban HIPSM, 2020 equilibrium, nongroup 125/110: −155k uninsured, −13% benchmark, −$7.3B a year; 100/100: −230k, −28%, −$15.1B; employer plus nongroup 125/110: −1.60M uninsured, −$27.6B a year.
- RAND COMPARE RR-3153 (2020): 0 to −1.2M uninsured on exchange; −$7B to −$24B a year in credit savings.
- To verify: file Urban's May 2022 public option report and RAND RR-3153 in `references/` with the MANIFEST updated, and read the tables cited.

## What is graded (L headline, A beside it; enrollment only)

1. **57020 pattern (verified):** in NG125, the drop in the uninsured rate is largest in the above-400% FPL band, and below-400% subsidy-eligible uninsured fall by less than half as much in percentage points (the "less than half" threshold is proposed).
2. **Enrollment envelope (graded only if filed under the rule above; otherwise reported):** NG125 insured gain +0.1M to +1.2M; persons leaving still-offered ESI under 0.5M.
3. **Dollar items are reported, never graded.** The envelope's net federal saving ($5B to $22B a year, 2020 dollars) is converted to model dollars (2026) by a rule fixed before any run: chain the realized change in CBO's average benchmark premium for 2021 to 2025 (62539, sheet `Figure 18`, rows 15 to 19: −4.07, −2.80, +3.68, +4.66, +5.51 percent) with the 2026 step projected before ARPA, so with no expiration effect (`references/baselines/2020_56571_federal_subsidies_2020-2030_data.xlsx`, sheet `Figure 3 - PercentageChangePrem`, row 9, "Gross Premiums for Benchmark Plans in the Marketplaces", 2026 column: +2.7 percent). Index **1.096** (my arithmetic: 1.0676 × 1.027), giving **$5.5B to $24.1B**. The 62539 series with its realized 2026 step (+25.16%) gives 1.336 and **$6.7B to $29.4B**, shown as the upper bracket. Coverage needs no adjustment.

No refitting. A miss gets a mechanism, with the v0.1.10 expectations beside it.

## Module behavior the score assumes (Step 6, default off, own tests)

- `28_public_option.R` runs under the 2021 log utility with `offer_kappa_size` and the D87 gate (needs a test on the v0.2 config).
- **Employer-open arm (build):** `po_employer_access = c("none", "small_group", "all_firms")`; eligible synthetic firms choose keep, drop, or buy the public plan, priced off the small-group ratios in `provider_price_ratios.csv`. The module records which blend of those ratios it uses.
- **Ramp (build):** `po_inertia_y1 = 0.40` rising to 1.00 by year 3 in `15_transition.R`; a warning when the public share of nongroup exceeds 50%.
- Phase 1 fixes stay in force: per-member `po_delta`; voluntary-ESI ledger gain $0 at `esi_decline_passthrough = 0`.

## Addendum (December 12, 2026): sources filed

Urban and RAND sources are now filed (`references/MANIFEST.md`, section "Step 5 preregistration sources", commit `d99f9ce`). Under the rule above, this addendum takes effect only if committed before this debate's first run; if any public option run precedes its commit, every item below stays reported only. The text above is not changed.

**Moves from reported only to graded (enrollment only, item 2):**
- NG125 insured gain +0.1M to +1.2M. Sources: Urban reform 3, −155k uninsured (`references/external/urban_po_2022-05_introducing/2020-03_Urban_Introducing_public_option_or_capped_provider_payment_rates_private_markets.pdf`, Table 2, PDF p. 17; same result in the full report, `external/urban_po_2022-05_estimating/...`, Table 1, PDF p. 11); RAND RR-3153 on-Marketplace scenarios 2 and 4, −1.1M to −1.2M, scenario 3 marginal (`references/external/rand_rr3153/2020_RAND_RR3153_Public_options_individual_health_insurance.pdf`, PDF pp. 10 to 11, p. 25).
- Persons leaving still-offered ESI under 0.5M. Source: Urban reform 1, "a very small number of workers leave employer coverage" when the plan is nongroup only (introducing report, PDF p. 7). The source gives no count; the 0.5M threshold remains the memo's.

**Stays reported:** all dollar items (item 3), the benchmark changes (Urban −13% and −28%), NG100's coverage against Urban's −230k (the registered table grades NG100 on coverage only against no band; none is added), and EO125.

**Corrections to the text above.**
1. **Urban dates.** Both Urban public option reports are dated **March 2020**, not May 2022; `2022-05` is the upload folder in the URL. "HIPSM, 2020 equilibrium" is right.
2. **RAND year and scenario 1.** RR-3153 reports **2022** results, not a 2020 equilibrium. Its scenario 1 (a public plan sold only off the Marketplaces, providers at 79% of commercial rates, credits passed through, no effect on the benchmark) gives −2.8M uninsured (PDF p. 10), outside 0 to −1.2M. Scenario 1 is excluded from the graded band. The registered memo envelope reads "RAND COMPARE (2020): 0 to −1.2M uninsured (on-exch)", so the on-exchange limit is in the source text the band was built from. Scenario 1 is a different policy: sold off the Marketplaces only, with no effect on the benchmark, and paying providers 79% of commercial rates. NG125 is sold on the exchange and enters the benchmark. Scenario 1 is reported beside the band, which is not widened.
3. **Urban's $27.6B (EO125).** It is the deficit effect of reform 5 and includes **$17.5B of higher income tax revenue** from lower employer premiums (introducing report, PDF p. 11), not federal spending alone. The model's commensurate line is the **convention** net (all ledger lines, including exclusion revenue from employer premium changes), not the bound. It stays reported, against the convention net only. Urban's nongroup deficit effects (−$7.3B, −$15.1B) contain no tax revenue change (PDF p. 7) and stay reported against the bound and convention lines alike.
