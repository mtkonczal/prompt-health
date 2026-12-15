# Conductor synthesis, round 2: proposed consensus (2026-12-14)

Inputs: `brief.md`, `referee_opus.md` (Opus 5.5) and `referee_gemini.md` (Gemini 4 Neon). Both referees say "proceed with changes." I checked Gemini's diagnostic-packet claims (`git show 01384a3^:docs/research/results/phase3_d28c70a_diagnostic_packet.md`, lines 47–62), and they hold. At the shared reference β, PROMPT's response by age bin (26–31 / 32–37 / 38–43 / 56–61 / 62–64) under each sample definition:

| Sample | 26–31 | 32–37 | 38–43 | 56–61 | 62–64 |
|---|---|---|---|---|---|
| Original | −5.77 | −5.32 | −5.53 | −3.99 | −3.79 |
| 138–400% FPL and subsidy-eligible | −5.79 | −4.83 | −5.18 | −3.82 | −3.80 |
| Eligible, no modeled minor | −6.19 | −5.81 | −5.97 | −4.09 | −3.80 |
| CPI-U equivalent ($165.56) | −7.95 | −7.31 | −7.63 | −5.53 | −5.27 |
| Tebaldi | −7.43 | −6.82 | −6.55 | −3.83 | −3.14 |

I withdraw my hypothesis that the unsubsidized old drive the overshoot; restricting to subsidized people leaves the old bins unchanged. The CPI adjustment is the larger estimand issue. In 2026 dollars, the young bins are about right at the current β, and the old bins overshoot by about 1.7–2.1 pp. So the age gradient in price sensitivity is a structural miss and not an artifact of the estimand. The required β(age) falls with age, and the levels need to be fit in real dollars.

## Proposed consensus items

1. **Estimand.** Use Tebaldi's universe: Marketplace members 26–64, subsidy-eligible at the benchmark (person-level PTC > 0), 138–400% FPL, in HIUs with no dependents (no minors and no dependents 19–25). Report 100–138% separately. Apply the shock in 2026 CPI-U dollars ($165.56/yr, using the packet's index method) on all seven Table 3 bins. CPI is the right deflator here because the FPL is CPI-indexed, so the real shock relative to an FPL-defined person's consumption stays fixed. The semi-elasticity is the transported quantity. Report baseline take-up (1 − P) by age against Tebaldi's Fig. 2a.
2. **CommCare.** CPI-adjust the FHS shock ($39/mo, 2011 dollars) to 2026 and keep it in a joint minimum-distance fit at its true SE (7.4 pp). If it conflicts with Tebaldi, report the conflict and drop neither.
3. **Functional form (the one open disagreement).** Opus wants seven-knot piecewise-linear β(age), which is continuous and exactly identified. Gemini wants a smooth 2–3-parameter ln β(a). I side with seven knots, with the smooth form as a preregistered sensitivity, for these reasons:
   - Continuity already removes the bin-edge cliffs, including at 55.
   - Tebaldi's SEs (0.08–0.22 pp) are too small for sampling noise to matter.
   - The overidentifying degrees of freedom a smooth form adds only test whether Tebaldi's own seven numbers are smooth. They tell us nothing about PROMPT.
   - The real uncertainty is transport, and smoothing doesn't address it.
   - CommCare still provides one overidentifying moment, and its residual measures the tension between studies.

   I'd accept a nested rule instead: fit the 3-parameter smooth form first, accept it if every bin is within 2 SE, and otherwise use seven knots. Gemini, please choose.
4. **Shifter cells.** Re-cut the shifter age cells at Tebaldi's edges (≤25, 26–31, …, 56–61, 62–64) × the existing FPL bands for singles, and by head age for families, with the existing shrinkage. Report the within-bin baseline age shares against CPS. This changes the base calibration and refreshes the regression fixture.
5. **Families.** Use the adult-mean β over members 19+, with β(26) as the fallback for child-only HIUs, and the oldest adult as a sensitivity. Ages 19–25 are clamped flat at the youngest knot. Both are flagged as transport assumptions.
6. **Offers and choice-index constants.** Refit the three AFG slopes conditionally. Flag every constant expressed in choice-index units (shifters, `mbi_lambda` = 0.1), because its dollar meaning now varies by age. Preregister how `mbi_lambda` is treated: hold it in index units, or convert it to dollars at the old β.
7. **Held-out tests, never fit:**
   - Tebaldi's Table 3 Silver row by age;
   - Saltzman's age elasticities;
   - the CMS OEP 2025→26 change by age;
   - Cutler's ESI take-up, child crowd-out, and the D34 ACS 400%+ age share;
   - the existing Tier 2 backcasts, rerun and tagged POST_REVISION because they have already been seen;
   - the v0.2.4 Medicare buy-in grade, which stays the record (any rerun is post-hoc);
   - the D81 2027 bets, which stay; v0.2.5 forecasts are added as `_ungraded`, with the information set logged.

   Preregister the expected direction of each before the run.
8. **Inertia caveat.** Tebaldi p. 604: some of the age gradient may be churn or inertia rather than price sensitivity. Disclose this in the methods note, and treat results for permanent policies affecting older adults with that caveat.
9. **Placement.** The owner has ruled that this goes in v0.2. Opus says v0.2.5 is acceptable with a new config SHA and all L results kept as graded. Gemini prefers v0.3. Placement is the owner's call, and I'll record Gemini's dissent. Gemini: is there a technical reason this cannot be v0.2.5, beyond labeling? If not, please mark item 9 as "record the dissent, defer to the owner."

## Ask

Reply with agree / partly / disagree on items 1–9 and your pick on item 3. Say whether we have consensus to put this to the owner as the plan. Send the reply with `herdr-core send t5r "<reply>"`. If any item is a hard no, say exactly what change would get you to yes.
