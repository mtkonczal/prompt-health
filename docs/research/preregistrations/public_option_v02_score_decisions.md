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

## Addendum, December 12, 2026 (Step 6 G4 build: definitions and units only)

Written while building the employer arm and the ramp, before any v0.2 public option run. It fixes definitions the rows above leave open. No graded item, threshold or arm changes.

**Employer access (`po_employer_access`, arm EO125, reported).**
- `"small_group"`: offers held at firms with fewer than 100 workers (CPS `NOEMP` 1 to 3). The federal small-group market is 1 to 50 employees, with a state option to 100. Neither the person file nor the synthetic firms split at 50, so the cut is under 100. `"all_firms"`: every offer.
- Price: the public plan sold to a firm uses the same payment rates, service weights, utilization (1.05) and loads (17% private, 8% public) as the nongroup plan. Private prices come from the `small_group_esi` row of `provider_price_ratios.csv` (Hanson et al. 2024: inpatient 1.85, outpatient 3.07, professional 1.31 times Medicare; drugs 1.00). The config records this blend in `esi_blend`. No private ESI price response is modeled, so the public-to-private employer price ratio is `q_esi = r_esi`. The `all_firms` sensitivity uses the same small-group ratios.
- What a worker sees: the same plan design and out-of-pocket costs, with the worker contribution multiplied by `q_esi`. The employer's share of the saving does not pass through to wages. The tax-exclusion line still prices employer coverage at private premiums, so EO125's exclusion change is overstated in cost. The EO125 dollar lines carry that label.
- Firm choice: at an eligible firm, each employer column is a composite of the private and public variants, with the plan's lambda, s0 and delta. The composite enters take-up, the offer value (log CV), and so the drop and gain probabilities. A holder's firm keeps the private plan with probability (1 − d)(1 − π_E), buys the public plan with (1 − d)π_E and drops with d. π_E is the composite public share of the kept offer: the ESI column for singles and the employer family column for family offer k. Buying firms are reported in millions of offer holders (CPS weights). When both holders in a family take self-only coverage (S12, SPO12), each eligible holder's plan switches. The marketplace-plus-self-only columns (SM1, SM2) are excluded: there the taker keeps private ESI.

**Ramp (`po_inertia_y1 = 0.40`).** Program year k counts from January 2028. Each effect against the paired no-plan state is multiplied by w(k) = 0.40 + 0.60(k − 1)/2: 0.40, 0.70, then 1.00 from year 3 on. That covers public enrollment, coverage, leavers and dollars. Year 3 equals the static steady state exactly. The filter is uniform, so year-1 coverage gain is also 40% of year 3. The expectation that it would be "somewhat more than 40%" cannot occur under this filter. That expectation stays as written and will be reported as a miss caused by the filter's form. The 50% warning applies to the public plan's share of nongroup persons.

**Two-way offers.** The public option's evaluators now claim the gain universe, so L runs with `offer_two_way = TRUE`. Known limit, pending a one-line change in `score_policy()`: with synthetic firms, a gainer's base offer value is computed from the scenario universe, which includes the plan. So a gainer's own change in offer value leaves out the plan's direct effect. The firm-average change still includes the holders' full effect. The projection's offer κ for the plan (`run_projection.R:321`) is fixed in Wave 2.

## Addendum, December 12, 2026 (Step 6 G4: exploratory results seen; freeze rule)

**Disclosure.** The G4 build addendum above was written before these runs. The following were then seen, before any graded public option score:
1. `test_po_v02.R` Part 2 (calibration L, base premium factors, synthetic offer drops, default `po_config()`): public employer plan 16.37M persons under `small_group` and 72.56M under `all_firms`; ESI persons 123.19M (access `none`), 124.18M (`small_group`) and 126.72M (`all_firms`); firms buying the plan for 12.90M of 101.98M holders (`small_group`); small-firm offer value mean +$131 (log CV, sample of 150 small-firm single holders).
2. Part 3 (log `choice_model/output/step6_g4/test_po_v02_run2_dev.log`): an unaffordable plan reproduced the no-option score to solver tolerance, and a `small_group` `score_policy` run on L with two-way offers gave benchmark −18.18%, offers lost 2.835M, and firms buying the plan for 14.52M of 101.98M holders. This run uses the NG125 nongroup arm (same `po_config()` defaults and current-law schedule), so it is a near view of NG125's benchmark.
3. The G4 review's fixed-factor diagnostics (base factors, no offer drops, `small_group`): 18.28M public employer persons, 54% of ESI persons at eligible (under-100) firms; 16.4% at equal price (`q_esi = 1`, the s0 share); the plan lowers gainers' base offer value by $118 on average (holders $302); the premium saving on public employer enrollees (total premium times 1 − `q_esi`) is $53.7B. Urban's reform 5 share (51% of ESI persons in the public option) was read during that review.
4. The revised `test_po_v02.R` routine tier, run after the code-error corrections below (L, fixed factors): small-firm family offer value mean +$763; families with two offers of mixed eligibility −$322 mean; the plan's effect on the gainer sample's base value before correction −$166; ESI premium base under synthetic drops $1,152.23B to $1,104.60B.

**Freeze rule.** No parameter, unit, design, tolerance, threshold or arm definition is set or changed after these runs, except to correct a code error against the text above. Each correction gets its own dated addendum with results before and after. NG125 graded items carry the label "exploratory employer-arm run seen". EO125 stays reported. An owner ruling on any open question below comes after these results were seen; it is recorded in its own dated addendum with results before and after, and every graded item it touches carries the label "ruled after exploratory results seen".

**Correction of fact.** The build addendum says the person file does not split at 50 workers. It does: CPS `NOEMP` 1 is under 10 workers, 2 is 10 to 49, 3 is 50 to 99. Only the synthetic firm cells stop at 100. `small_group` stays `NOEMP` 1 to 3 pending an owner ruling; the `NOEMP` 1 to 2 subset is reported beside it.

**Open owner questions** (stated, not resolved here):
- The firm-size cut for `small_group`: under 100 or under 50 workers, now that numbers have been seen.
- Whether s0, a nongroup issuer-count share, is the right equal-price public share for the employer arm.
- The employer's premium saving does not pass through to wages, so EO125's convention net is not comparable to Urban's $27.6B, which includes $17.5B of income tax revenue.
- The pass-through convention itself. On L, an employer's saving from dropping an offer becomes taxable wages (`esi_passthrough = TRUE`), but the saving from buying the cheaper public plan does not (`esi_decline_passthrough = 0`). The two are inconsistent, and the CBO/JCT constant-compensation convention would pass both through. At fixed factors the difference is about $12.8B a year of revenue.

### Addendum, December 12, 2026 (Step 6 G4: code-error corrections)

Both are code errors against the text above, corrected under the freeze rule. Before and after are measured at fixed base premium factors with no offer drops, `small_group`, default `po_config()` (exploratory; log `choice_model/output/step6_g4/fix_before_after.log`). No parameter changed.

1. **Gainers' base offer value.** With `offer_gain_dw = "holders"` (L), `eo_scenario()` took the gainers' base offer value from the scenario's gain universe, which carries the plan. `score_policy()` now sets the base universe to the same universe with the plan removed (`p2_gain_base_noplan`, `16_scenario.R`), only for public option runs. Over 13,647 gainers (35.78M, CPS weights), the base value minus the no-plan value goes from −$118 on average (−$98 small-firm, −$152 other) to $0. So a gainer's own change in offer value at an unchanged schedule goes from $0 to −$118 on average. This changes NG125's two-way offer response; no NG125 score has been run with it.
2. **Exclusion line pricing.** The ESI exclusion line priced public employer coverage at private premiums. It now prices it at `q_esi` (0.686) times the private premium, total and worker share alike, only when the employer arm is on (`ledger_esi_state`, `18_ledger.R`). The line is labeled "no wage pass-through". ESI premium base against the no-plan pairing: +$0.29B before, −$52.66B after. Exclusion line change (deficit cost): +$0.10B before, −$3.77B after, all from lower worker contributions. The employer part (+$12.76B of revenue before pass-through) is zeroed by `esi_decline_passthrough = 0`, consistent with no wage pass-through. Pricing at the public premium is the code-error correction. Leaving the employer saving out of wages is not a correction but the existing convention, applied as it stands; whether it should change is an open owner question above.
