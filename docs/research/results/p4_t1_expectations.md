# P4 T1 ledger: expectations, written BEFORE the first ledger run (2026-11-29)

Scenario scored: current-law 2026 base vs the enhanced credit schedule (`applicable_pct_schedules()$enhanced`), calendar year 2026, premium loop solved, no offer response (`offers = none`). Everything below is annual, billions of dollars, calendar-year (CY) 2026 units unless stated. Deficit-increasing numbers are positive.

## Anchors (all local; cited by file)
- CBO 60437 (`references/text_extracts/2024-06_60437_permanent_ePTC_extension_letter.txt`, p. 3-4 and Table 2): permanent extension 2025-2034 = PTC outlays +$250B, PTC revenue reduction (credit offsetting tax liability) +$164B (so 40% of the PTC increment is a revenue reduction), Medicaid/CHIP +$21B, BHP/1332 +$17B, other outlays -$13B; ESI compensation shift to wages +$101B revenue; employer penalties +$3B; net deficit +$335B. Per year about: outlay +25, revenue reduction +16, Medicaid +2, ESI revenue +10, net about +32 to +34 (Table 2: FY2027 32.0, FY2028 34.2).
- CBO 62539 Table A-1 (`2026-07_62539_federal_subsidies_2026-2036.txt`, p. 20; the brief's "PDF p. 24"): FY2026 current-law federal outlays, Medicaid by group: ACA adults 153, otherwise-eligible adults 73, children 88, blind/disabled 197, 65+ 131, CHIP 25 (total 668). PTC FY2026: outlays 88, revenue reductions 17 (16% revenue share); FY2027: 69 and 9 (12%).
- CBO 62539 Table A-2 (same file, printed p. 22, PDF p. 26): average monthly enrollment, CY2025 / CY2026, millions: ACA adults 15.5 / 15.3, otherwise-eligible adults 14.0 / 14.3, children 30.2 / 29.9, disabled 7.5 / 7.6, 65+ 6.0 / 6.2, CHIP 7.3 / 7.3. Population: full-benefit enrollees, Social Security area population, same table family as A-1 ("medical services only for full-benefit enrollees", A-1 note c).
- KFF EHBS 2025 Summary of Findings p. 2 and p. 4: average premium single $9,325, family $26,993; worker contribution single $1,440, family $6,850.

## Line-by-line expectations (enhanced credit vs current law, CY2026)
1. PTC, change in gross cost (outlay + revenue reduction): model should land at about $40-50B (Session 15 task 2 found $49.8B for the change; CBO's decade average is about $41.5B per year). Prior finding: the model's federal cost runs 30-45% above CBO, so a gross increment up to about $55B is not a surprise.
2. PTC split of the INCREMENT: revenue-reduction share 30-45% (CBO 40%). The increase goes disproportionately to people above 400% FPL and to middle incomes with positive income tax liability, so the share should be well above the stock share.
3. PTC split of the BASE (current law): revenue share 8-20% (CBO 62539: 11% to 16%). The base is mostly low-income credit recipients with little liability.
4. Medicaid/CHIP federal LEVEL (all groups, FY2026-equivalent): about $620-700B (CBO 668). Model Medicaid persons are 79.1M against CBO's 80.5M, so a level about 2% below CBO is the expected center. Per-enrollee federal spending derived from A-1/A-2 (FY-weighted enrollment 0.75 CY2026 + 0.25 CY2025): ACA adults about $9,970, otherwise-eligible adults about $5,150, children about $2,930, disabled about $25,800, 65+ about $21,100, CHIP about $3,420.
5. Medicaid/CHIP federal CHANGE under the enhanced credit: small. CBO has +$2B per year. Expect |change| below $5B; sign either way (the credit pulls a few CHIP/Medicaid-eligible children's families toward the marketplace and may pull some uninsured eligible people in).
6. ESI exclusion offset (labelled, full wage pass-through): sign must be a revenue GAIN if ESI falls. CBO is about +$10B per year including the offer response; this run has NO offer response (offers = none), so only choice shifts out of ESI count. Expect about +$1B to +$8B. Unit check: one person leaving single ESI is about 9,325 x (marginal fed+employee rate about 0.20 to 0.30, plus employer 7.65%) = about $2,600 to $3,500; a family policy is about 2.9 times that.
7. NET federal cost (PTC gross + Medicaid change - ESI offset): about +$38 to +$50B per year against CBO's +$32 to $34B.
8. CY to FY: FY(t) = 0.75 CY(t) + 0.25 CY(t-1). For a policy starting 1 January of the model year the first FY is 0.75 of the CY number; the steady-state FY equals CY if the policy is flat. Both are printed.

## Red flags (any one means stop and diagnose before reporting numbers as sound)
- PTC outlay + revenue differs from `score_policy()$ptc$full$scen_B` by more than 1e-9 relative (the split must add back exactly).
- PTC revenue share of the increment under 15% or over 60%; of the base over 30%.
- Medicaid federal level outside $580-720B, or any group's per-enrollee figure that is not within 2% of the hand-computed values above.
- ESI offset with the wrong sign (revenue loss when ESI falls), or above $25B in this no-offer-response run.
- Any existing `score_policy()` field not bit-identical to main; Switch A or B coverage not reproducing D45 exactly.

## What does NOT count as a surprise
- Net above CBO by 20-45% (known cost gap, NewPath section 6; T1 only measures it, T2 does not fix it either).
- Marginal-rate approximation giving an ESI offset a bit above or below the simple unit check, because rates vary by earner.
