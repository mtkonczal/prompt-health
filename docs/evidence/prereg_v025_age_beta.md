# Preregistration: v0.2.5 age-specific logit scale (2026-12-14)

Owner decision (Mike Konczal, 2026-12-14): fix inside v0.2. The scalar logit scale β is HISIM2 structure that v0.2 should have dropped when it moved to literature calibration. Tebaldi (2025) is a Tier 1 literature input, and PROMPT should reproduce it as closely as the model allows. Consensus record: `docs/research/age_beta_consensus/` (brief, two referee reports in two rounds, `consensus.md`). Gemini 4 Neon's dissent on the version label (it prefers v0.3) is recorded there. Nothing in this file has been run.

## What changes

1. **Tebaldi estimand.** The target is Tebaldi (2025) Table 3, row 3, all seven bins: 26–31, 32–37, 38–43, 44–49, 50–55, 56–61, 62–64. The values are −7.434, −6.822, −6.552, −5.690, −4.860, −3.832 and −3.137, with SEs 0.203, 0.224, 0.215, 0.136, 0.108, 0.097 and 0.078. PROMPT's universe mirrors Tebaldi's sample (pp. 593–594):
   - Marketplace members aged 26–64.
   - Benchmark PTC > 0 at baseline (`sp$ptc > 0` for singles, `fp$ptc > 0` for the HIU). This is a person or HIU attribute, not the plan chosen.
   - Projected income of 138–400% FPL.
   - HIUs with no dependent (`hiu_member_type == 3` absent). PROMPT puts nondependent children aged 19–25 in their own HIUs, which already fall outside the 26–64 range.

   The 100–138% FPL group is reported separately. The shock is $120/yr per covered Marketplace member in 2014–17 dollars, converted to 2026 CPI-U dollars as $120 × 330.724 / mean(236.736, 237.017, 240.007, 245.120) = $165.555. This is the d28c70a index method. The transported quantity is the semi-elasticity, measured as the percent change in Marketplace enrollment within the bin. Baseline take-up q = P(MKT) / P(MKT, OFF, UN) is reported by age against Tebaldi Fig. 2a.
2. **CommCare.** The FHS shock is $39/mo in FY2011 dollars, converted to 2026 CPI-U using the FY2011 average index. CommCare enters a joint minimum-distance fit at its true SE (7.4468 pp). The [−27%, −24%] gate is retired.
3. **β(age): the owner directive is to mimic Tebaldi.** The primary form is continuous piecewise-linear β(age) with seven knots at Tebaldi's bin midpoints (28.5, 34.5, 40.5, 46.5, 52.5, 58.5, 63), flat outside that range. It has seven parameters for seven moments, so it reproduces all seven of Tebaldi's numbers. It avoids jumps at bin edges that Tebaldi's step bins would put into counterfactuals, such as at 55/56 for the Medicare buy-in. Two sensitivities are reported but never selected: Tebaldi's literal step-per-bin β, and quadratic ln β. Monotonicity is reported, not imposed.
4. **Families.** β for the HIU is the mean of β(age) over members aged 19 and over. Child-only HIUs use β(26). The oldest adult's β is run as a sensitivity. Ages under 26 are flat at the 28.5 knot. These are flagged as transport assumptions, because Tebaldi's sample has no families with children.
5. **Shifter cells.** Age bands are cut at Tebaldi's edges (≤25, 26–31, …, 56–61, 62–64) for singles, and on head age for families, crossed with the existing FPL bands. A cell below `min_cell_n` pools first with the adjacent age band in the same FPL band, then follows the existing rule. Diagnostic 0b audits cell counts and pooling at locked L before any fit.
6. **Offers and index constants.** The three AFG offer slopes are refit conditionally on β(age). ESI offer rates are reported by the age mix of each firm's workers. `mbi_lambda` = 0.1 stays in index units (dimensionless log-sum scale). `mbi_delta` and the other fixed index-unit constants are disclosed as dollar-rescaled by 1/β(age).
7. **θ = 0, μ = 0.5, offer_temp_mult** are unchanged.

## Sequence and stop rules

- **0a.** At locked v0.2.4 L, run the combined estimand (item 1) at both $120 and $165.555, for all seven bins, with take-up by age. Report only.
- **0b.** At locked L, audit the re-cut shifter cell counts and pooling. Report only. If more than 10% of 138–400% Marketplace-observed weight falls in pooled cells, stop and bring it to the owner.
- **1.** Scalar-β decomposition: refit scalar β on items 1–2 with the new cells. Report the β, the seven bins and the CommCare residual.
- **2.** Fit β(age) on the seven knots plus CommCare (8 moments, 7 parameters), then refit the offer slopes conditionally. Stop if the solve fails to converge, if any knot hits a bound (0.2× to 5× the scalar β), or if the Jacobian condition number exceeds 10^4.
- **3.** Install as v0.2.5 L with a new config SHA. Refresh the fixture. Run the fast and slow tests.
- **4.** Run the held-out comparisons and rerun the scorecard.

## Held-out comparisons, never fit, with expected directions

| Comparison | Expected direction vs. v0.2.4 |
|---|---|
| Tebaldi Table 3 row 4 (Silver own-price, by age) | Young-to-old ratio rises toward Tebaldi's 1.58 |
| Saltzman (2019) by age: 18–34, 35–54, 55+ | Gradient steepens |
| CMS OEP 2025→26 change by age band | Older-age declines shrink relative to younger |
| Tier 2 2025→26 ePTC expiration (currently −26% vs. a −22 to −10 band) | Contraction shrinks toward the band, because CPI deflation lowers β at all ages |
| Enhanced-credit ESI drop (−7.34M vs. CBO −3.5M) | Shrinks |
| Medicare buy-in take-up, ages 55–64 | Falls; ESI draw falls |
| Cutler ESI take-up, child crowd-out, D34 ACS 400%+ age share | Report only; no direction claimed |
| Tier 2 expiration >400% FPL row (−30% vs. a −35 to −55 band) | *Added after step 1, before step 2 and Tier 2:* moves further outside the band, because lower β at older ages mutes the response |
| ePTC enhanced-credit ESI loss | *Added after step 1:* shrinks |

Information set at this writing:
- Tier 2 backcasts, the v0.2.4 Medicare buy-in results and the CBO/Urban comparisons were seen under v0.2.0–v0.2.4.
- The CMS OEP 2026 PUFs with age bands are staged in `data/raw/cms_oep_2026_2026-11-25/`. Whether the age-band 2025→26 change was examined: v0.2 used the OEP files for level targets and metal shares, and no age-band change comparison is on record in `results/`.
- Whether 2027 OEP snapshots are public is not checked as of this writing.

How Tier 2 results are labeled after this revision is pending an owner ruling (see the session record). Disclosure is the default.

## What does not change

Base file, PolicyEngine cache, plan designs, risk pool, ledger, θ, μ and the Tier 2 tolerances. D81 2027 forecasts stay on record. New v0.2.5 forecasts are written as `_ungraded`.
