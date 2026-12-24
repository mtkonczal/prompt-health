# Consensus plan: age-specific β in PROMPT (2026-12-14)

Parties: the Conductor (Claude Opus 5.5), an Opus 5.5 referee and a Gemini 4 Neon referee. Both referees answered "consensus: yes" in round 2 (`referee_opus_round2.md`; Gemini's round-2 reply is quoted in the session). The owner rules. Nothing has been run or edited in the model.

## Finding

A single logit scale β on CBO's 2021 expected log consumption form cannot reproduce the age gradient in Tebaldi (2025). Tebaldi estimates a separate premium coefficient for each of seven age bins (pp. 598–599). In PROMPT, the young/old ratio is about 1.42 at any β, against a target of 2.00. Restricting the sample to Tebaldi's universe barely changes this (d28c70a packet). The scalar β is HISIM2 structure carried into v0.2, and D82a weakened the target to fit it. hisim_py has the same scalar-β design (spec lines 292, 404, 427) and is not a from-scratch estimation. Separately, every Tier 1 literature shock is applied in nominal 2026 dollars. That is an error in the current L whether or not β varies by age: Tebaldi's $120 in 2014–17 dollars is $165.56 in 2026 CPI-U dollars.

## Plan (v0.2.5, subject to owner sign-off)

0. **Two diagnostics at locked L, before any fit.**
   - (a) Run the combined Tebaldi estimand with the $165.56 shock. Confirm that couples are charged per covered Marketplace adult.
   - (b) Re-cut the shifter cells at locked L and audit cell counts and pooling rates.
1. **Estimand.** Marketplace members aged 26–64 who are subsidy-eligible at the benchmark (person-level PTC > 0), have income of 138–400% FPL, and are in HIUs with no dependents: no minors, and no dependents aged 19–25 under an explicit code rule. Report the 100–138% FPL group separately. Use all seven Table 3 bins and apply the shock in CPI-U 2026 dollars. The transported quantity is the semi-elasticity. Report baseline take-up (1 − P) by age against Tebaldi's Fig. 2a.
2. **CommCare.** Convert the FHS shock ($39/mo in FY2011 dollars) to 2026 CPI-U dollars, about $57/mo. Keep CommCare in a joint minimum-distance fit at its true SE of 7.45 pp, and retire the old [−27%, −24%] hard gate. Report any conflict with Tebaldi rather than dropping either source.
3. **Scalar-β decomposition step.** Refit scalar β under items 1–2 and the new shifter cells, and report the result. This separates the effect of correcting the estimand from the effect of adding age structure.
4. **Functional form, nested rule.**
   - First fit ln β(a) = c0 + c1(a − 45) + c2(a − 45)², flat below 26. Accept it if all seven bins land within ±2 SE.
   - Otherwise use a continuous piecewise-linear β(age) with seven knots at the bin midpoints (28.5 to 63.0), flat outside that range, and check monotonicity.
   - Report the form that is not selected as a sensitivity.
5. **Shifter cells.** Cut the age cells at Tebaldi's bin edges (≤25, 26–31, …, 62–64) and cross them with the FPL bands; families use head age. A thin cell pools to the adjacent age bin within the same FPL band, not to an FPL-only cell. Report the baseline age shares within each bin against CPS.
6. **Families.** Use the adult mean of β over members aged 19 and over, with β(26) for child-only HIUs. Run the oldest adult's β as a sensitivity. Ages 19–25 are flat at the youngest knot. Both are flagged as transport assumptions.
7. **Offers and index constants.**
   - Refit the three AFG offer slopes conditionally, and report ESI offer rates by the age mix of each firm's workers.
   - `mbi_lambda` = 0.1 is a dimensionless log-sum scale (`26_medicare_buyin.R:17,22`), so hold it at 0.1 in index units and disclose that its implied dollar dispersion scales with 1/β(age). This resolves the Opus/Gemini difference on that parameter in Gemini's favor.
   - `mbi_delta` and the other fixed index-unit shifters get the same disclosure.
8. **Held-out tests (never fit), with expected directions preregistered.**
   - New comparisons: Tebaldi's Table 3 Silver-elasticity row; Saltzman's elasticities by age; the CMS OEP 2025→26 change by age (record whether anyone has already looked at it); Cutler's ESI take-up; child crowd-out; and the D34 ACS age share above 400% FPL.
   - Tier 2 backcasts are rerun and tagged POST_REVISION. The expected direction is a smaller expiration contraction, because CPI deflation lowers β at every age.
   - The v0.2.4 Medicare buy-in grade stays as the record.
   - The D81 2027 forecasts stay. The v0.2.5 forecasts are added as `_ungraded`, along with a log of what information was available, including whether 2027 OEP snapshots are already public.
9. **Inertia caveat.** Some of Tebaldi's age gradient may reflect churn or inertia (p. 604). Disclose this in the methods note.
10. **Release.** New config SHA. All L results are kept as graded. A preregistration and an owner decision record are written before any run.

## Recorded dissent

Gemini prefers to ship this as v0.3 rather than v0.2.5. In round 2 it said there is "no hard technical blocker" once the release-versioning safeguards in item 10 are enforced. The owner has ruled v0.2.

## Expected direction (for the record)

In real dollars, β falls at every age. Rough ratios to the current β, by bin: 0.93, 0.93, 0.86, 0.69, 0.60. The β for young adults barely moves, and the β for older adults falls by about 30–40%.
