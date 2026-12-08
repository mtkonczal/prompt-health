# Grid addendum (December 8, 2026): a federal ledger on the 2026-34 path

Owner ruling 2026-12-08: "Build a path ledger" (closes the open part of finish line item 2: net federal cost on the path). Addendum to `docs/research/decisions/grid_decisions.md` and `grid_expectations.md`, registered before the ledger runs. The grid's coverage and gross credit results (`docs/research/results/grid_results.md`) are already seen; this adds dollars only, with no change to any coverage number.

## Design

Accounting only, behind a default-OFF command-line flag `--ledger` in `run_projection.R`. With the flag off, no row and no number changes. For each policy scenario in each calendar year t, on that year's model objects (the same `S`, `F`, baseline evaluation and scenario evaluation the path already uses):

1. **Gross credit change:** the existing `d_ptc_full_nominal_b`. Not split into outlays and revenue reductions on the path (the split needs year-t tax liability, which the person file has only for 2026).
2. **Medicaid/CHIP federal change:** `ledger_medicaid()` (the static ledger's function, unchanged) on the year-t base and scenario evaluations, priced at year-t federal outlay per enrollee by group. Per enrollee = CBO 62539 Table A-1 FY(t) federal outlays by group divided by Table A-2 enrollment on the fiscal-year basis (0.75 CY t + 0.25 CY t-1), the same construction as the static 2026 figure. Nominal dollars.
3. **Employer-exclusion revenue gain:** `ledger_esi_state()` (unchanged) on the year-t base and scenario, with the 2026 premium base (KFF 2025 × 1.06) scaled by an exclusion-value index: CBO 62539 Table A-1 tax exclusion for employment-based coverage per ESI enrollee (Table A-2, fiscal basis), year t over 2026. This index carries both premium growth and CBO/JCT's drift in marginal rates; the model's own marginal rates stay at their 2026 values, so the index is the only source of growth. Nominal dollars.
4. **Net federal cost** = 1 + 2 - 3, by calendar year, nominal $B; also 2026-34 sums and a fiscal-year version (`ledger_fiscal()`: 0.75 CY t + 0.25 CY t-1, with CY 2025 = 0).

New code: year-indexed tables and two helpers in `R/18_ledger.R` (`LEDGER_A1_PATH`, `LEDGER_A2_PATH`, `ledger_medicaid_per_enrollee_year()`, `ledger_esi_index()`); the existing static functions and constants are untouched. Test `choice_model/tests/test_path_ledger.R`: transcription against the printed subtotals of Tables A-1 and A-2 in every year; the 2026 per-enrollee table identical to `ledger_medicaid_per_enrollee()`; the ESI index equal to 1 in 2026.

## Registered checks (pass, or the path ledger is not reported)

- **2026 equals the static ledger:** path net federal cost in 2026 equals the static grid's net (low $1.77B, medium $21.04B, high $40.79B) to $0.01B. The 2026 path year and the static run share the same objects and prices.
- The test file passes; default gates (`GATE_SCOPE=current`) stay IDENTICAL.

## Expectations (mechanism)

- **Net/gross stays near the 2026 ratio** (high 0.84, medium 0.82, low 0.84) and drifts down slightly. The exclusion offset grows with the exclusion value per ESI enrollee (+54% from FY2026 to FY2034, about 5.6% a year) and with a slightly larger employer loss, faster than gross credits (+50% for high, 2026 to 2034).
- **High, 2034:** gross $73.0B; exclusion gain about $14-15B (9.2 × 3.58/3.50 × 1.54); Medicaid about $2B; net about $60B (0.80-0.85 of gross). **2026-34 sums:** high net $410-440B, medium $215-235B, low $32-36B.
- **Medicaid per enrollee is a known weak spot, stated now.** CBO's per-enrollee cost for ACA expansion adults rises 45% from FY2026 to FY2034, mostly because P.L. 119-21 shrinks enrollment while outlays hold. That is an average-cost effect, and applying it to marginal enrollees overstates their cost. The Medicaid line is 3-4% of net, so this moves net by under 1%; it is reported as a line, not adjusted.

## Limits

Disclosed after review (cleared, no required changes):
- Calendar-year persons are priced at fiscal-year prices, the static ledger's own convention. On growing lines this understates by about a quarter-year of growth, roughly 1.4%. The fiscal-year net applies its own lag on top, so the **calendar-year net is the headline**.
- Table A-2's employment-based count includes TRICARE and VA (note e). It cancels in the per-enrollee ratio while their share is stable.
- The ledger's Medicaid and employer-exclusion prices come from CBO/JCT tables, while the model's behavioral ESI premiums follow the premium-growth model's path (H). The gap is accounting only.
- CHIP per-enrollee cost bends in FY2030-31 because CBO's baseline drops CHIP enrollment (7.1M to 3.6M).

No credit split on the path; marginal tax rates held at 2026 (only the index moves); Medicaid priced at CBO's average cost by group; calendar-year model against fiscal-year prices (the fiscal-year net is a conversion, not a separate model). No uncertainty range.
