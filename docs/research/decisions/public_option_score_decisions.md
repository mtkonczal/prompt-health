# Public option score for the letter: decisions (D28, D74)

December 8, 2026. PROMPT v0.1.10 (`d72`) plus the public option module (`choice_model/R/28_public_option.R`). Owner direction 2026-12-08: model the public option "as a plan people could choose if available"; "this is the current project we're working on, so prioritize it." Design rulings: `public_option_design_rulings.md` (owner-delegated, with the 2026-12-08 addendum). Registered before any reported run, with `docs/research/preregistrations/public_option_score_expectations.md`. Revised before registration after adversarial review (lead figure, rho over the window, bug-fix rule, code commit, offers-arm expectations, employer and Medicaid bound).

## Code

Model code at `dc3f378` (`po-choice` fast-forwarded into `main`). The full gate suite passed on that tree before registration: every step exit 0, and `ident_d72`, `projid_d72`, `ident_legacy`, `ident_new`, `projid` IDENTICAL (log in the results memo). The one code addition allowed after registration is reporting only: the bound-row inputs and the coverage-by-income rows below, behind default-OFF output, gated before any headline run.

**Bug-fix rule.** A code fix found after the headline runs gets a dated addendum here; every affected run is rerun; old and new results are reported side by side. No parameter, tolerance or knob moves after the headline runs are seen.

## Policy scored

A federal public plan sold in every state's individual market, on and off the exchange, in bronze, silver and gold, from January 1, 2028. It pays hospitals 125% and physicians 110% of Medicare, drugs at 95% of private prices; providers must participate. Premiums are set to cover the plan's costs (ratio pricing, ruling 9). It joins the single risk pool with full risk adjustment. Start-up costs are not priced (a stated gap, zero in the ledger). Two pairings (ruling 7): the public plan under current law, and the public plan with the enhanced credits made permanent.

## Runs

Aligned projection, `d72`, ledger on, start 2028:

`run_projection.R aligned 2026:2035 baseline,perm_hh,perm_offers,po,po_enh,po_offers,po_enh_offers <tag> --preset=d72 --ledger --po_start=2028 --po=<config>`

Each call runs both pairings, with and without the employer offer response. Increments against each pairing's own no-option path:

| Pairing | Offers arm (letter) | No-offer arm (tested against the smoke) |
|---|---|---|
| Current law | `po_offers` - `baseline` | `po` - `baseline` |
| Enhanced | `po_enh_offers` - `perm_offers` | `po_enh` - `perm_hh` |

Full-window calls (all other `po_config()` values at defaults: rates_125_110, blended private 1.5, util 1.05, loads 8% / 17%, delta 0, rate-growth path on):

| Call | Statute | lambda | rho | wedge |
|---|---|---|---|---|
| H1 | current_law | 0.25 | 0.25 | 0 |
| H2 | current_law | 0.5 | 0.25 | 0 |
| H3 | po_benchmark | 0.25 | 0.25 | 0 |
| H4 | po_benchmark | 0.5 | 0.25 | 0 |
| H5 | po_benchmark | 0.25 | 0.25 | 0.05 |
| H6 | po_benchmark | 0.5 | 0.25 | 0.05 |
| R0 | current_law | 0.25 | 0 | 0 |
| R5 | current_law | 0.25 | 0.5 | 0 |

R0 and R5 run the full window because ruling 13 puts rho 0 and 0.5 in the headline table. The wedge range under the alternative statute is 0 (full risk adjustment) to 0.05, about twice the 2026 smoke's no-risk-adjustment gap (relative risk 1.023), allowing for health-based selection the model does not see.

Calendar-year 2030 sensitivities (`<years>` = 2030; H1 otherwise; both pairings, both arms; reported as single-year effects next to H1's 2030, never as window totals): lambda 0.1; delta -600 and +300; rates_100_100; blended private 1.3 and 1.7; util 1.00 and 1.10; public load 5% and 12%; exit bound; rate-growth path off (`years_since` held at 0).

**Non-convergence.** A configuration that fails to converge in any year is reported as failed for that year; its window total is not computed, and the converged years are shown. No rerun with new tolerances without a dated owner addendum.

## What the letter leads with (fixed now)

1. **Lead: the current-law pairing, current-law statute, offers arm**, stated as the range from H2 to H1 (lambda 0.5 to 0.25), never a single point chosen later. Net federal cost uses the **bound** definition below; the convention figure is shown next to it.
2. Second: the enhanced pairing, same statute, arm and range, same bound rule.
3. Third: the alternative statute (H3 to H6 range, both pairings).
4. Rho 0 and 0.5 (R0, R5) in the same table as the lead.

## Employer and Medicaid bound

The 2026 smoke put $7.7B of a $23.4B saving on 2.44M people leaving a still-offered ESI plan for the public plan, giving up about $18.5K of employer contribution to pay $7.0K to $10.5K. The worker's choice ignores that cash while the ledger books it as wages (fixed-compensation convention, broadly CBO's). The pattern looks like logit leakage into an improved nongroup nest. The Medicaid line (-$2.0B) has no policy channel either: the policy does not change Medicaid eligibility, and leaving Medicaid for a public plan bought at full price is the same pattern.

- **Bound net** (the lead): net federal cost with two changes removed: (a) the employer exclusion change from take-up decline among workers whose offer is unchanged, and (b) the Medicaid/CHIP line change. Employer offer drops stay in (legitimate under the convention).
- **Convention net**: every ledger line, shown next to the bound.
- The coverage table reports persons leaving still-offered ESI and persons leaving Medicaid for the public plan, by year.

## Reported (no outside comparator)

Ruling 17: no CBO comparator. These are model predictions registered against the expectations file; misses are flagged, not smoothed.

1. **Net federal cost**, bound and convention, FY2026-35 and FY2028-35 (`ledger_fiscal()`, FY t = 0.75 CY t + 0.25 CY t-1), with the lines: PTC, Medicaid/CHIP, employer exclusion offset (decline and drops separately), public plan backstop, start-up (zero). Receipts and plan cost as memo lines.
2. **Coverage by year**: insured, marketplace, public plan enrollment (on and off exchange), Medicaid, outside-marketplace nongroup, employer (ESI-priority primary source, D36r); the two leakage counts above; insured change by FPL band (<138, 138-250, 250-400, 400+) and credit status.
3. **Benchmark premium**: private silver factor and effective benchmark, percent change against each pairing's no-option path.
4. **Diagnostics** (per run, appendix): public share by tier and FPL band; public-to-private final price ratio by tier; private and public silver loads; relative risk of the public pool (standard claims); converged flag; employer offers lost.
5. **2028 decomposition**, no-offer arm, H1 and H2, **both pairings** (`po_decomp.R` sequential order and its reverse): benchmark rule, private price response, plan mix (credit capped at the public premium), enrollment, Medicaid, employer exclusion.
6. **Phase-in** (ruling 16): window totals also with `transition` (lambda 0.70), and first-year (2028) public enrollment next to the steady state. The transition layer does not slow switching to the public plan, so the first years stay overstated: stated.

## Fitted, held out, already seen

- Fitted: nothing in the public option. `beta`, `offer_kappa`, `un_debt_theta` and the shifters are `d72`, fit to CBO 60437 and 2026 enrollment, before the public option existed.
- Judgment, not fitted: every parameter in the rulings table (rates, loads, util, lambda, delta, rho, s0, wedge, rate growth).
- Already seen (all exploratory, 2026 static unless noted, enhanced credits):
  - no-offer arm, central: net $12.9B against $36.3B for enhanced alone (saving $23.4B) and its decomposition; rho 0: net $20.9B;
  - lambda 0.5: 13.7M public enrollees, net $14.0B; lambda 0.1, delta -600 / +300 (`po_sensitivity_exploratory.csv`);
  - public enrollment 18.7M at lambda 0.25; benchmark -13.9% against base current law (-8.2% against enhanced alone); silver loads private 0.287, public 0.259 (before fixes B and C);
  - offers arm: net $18.8B against base current law; ESI change -16.24 (decline -6.78, drops -9.45);
  - ESI decline diagnostic (`po_esi_decline_exploratory.csv`): 2.44M leave still-offered ESI, 1.37M at 400%+ FPL;
  - 2028 projection smoke (before fixes B and C): `po` insured +3.35M, `po_enh` +6.56M against current law;
  - singles-only po_benchmark smoke: benchmark -12% to -24%, uninsured up slightly.
- Not seen: any current-law-pairing dollar figure; enhanced alone with offers in 2026 (so the offers-arm increment); any year after 2028; any po_benchmark run with families; the wedge; every window total.

## Known gaps stated in advance

- Static re-sorting with no inertia; the transition layer does not slow switching.
- The ESI and Medicaid leakage above; the bound treats it, it does not fix the choice model.
- Representative private silver is priced at the second-lowest private silver; the public-private gap is overstated by about 2% of the silver premium (addendum).
- No provider supply, access or network response to Medicare-linked rates; no political pressure on the public price.
- At a 50-70% market share, HHS risk-adjustment transfers would be scaled by a statewide average premium that is mostly the public plan's own; private exit beyond the two-issuer bound is not modeled.
- Rate-growth path from CBO 57020 p.15 (2020-2030), stretched to 2035.
- State-based marketplace states: premiums and plan counts imputed from HealthCare.gov averages; the rating area is not on the person file, so state means stand in for area ratios (Smin/S2, issuers).
- No BHP or section 1332 pass-through line; no start-up cost.
- The path ledger does not split the exclusion line into income tax and payroll tax, so on-budget and off-budget effects are not separated.
- Public plan receipts and claims are memo lines. CBO would likely record them as federal receipts and outlays, gross; under self-financing they net to zero.
- Baseline: the aligned path follows CBO's February 2026 baseline; P.L. 119-21 sec. 71301 is off by default and absorbed by the alignment (as in item 3).

## Outputs

`choice_model/analysis/po_score_tables.R` (reads the run CSVs, writes `results/public_option/`), results memo `docs/research/results/public_option_score_results.md`, then the letter in the CBO template, rendered with `docs/research/results/render/render_memo.sh`.
