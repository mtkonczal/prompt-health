# Validation scorecard design

December 11, 2026. This is a design, not a ruling. It serves the finish-line item "a methods and validation note" and gives Phase 4 a scorecard to extend. It does not change the Phase 3 gate. Running these tests changes no parameter, config or lock. Results are reported as registered, and a test used to justify a model change stops counting as held-out (D28).

## Ground rules

1. **Match the estimand.** Each test states its timing (OEP selections, February paid, June, or full-year average), its universe (Marketplace, individual market, on-exchange or not) and its income concept (projected or annual FPL, application or survey). The model is a static full-year equilibrium.
2. **Held-out status.** Each test is labeled fitted, held-out or diagnostic. Held-out tests are preregistered with a decisions and an expectations file before any value is computed. A held-out test seen before its v0.2 run is labeled not blinded.
3. **Verdict form.** Pass, fail high, fail low or inconclusive, under a band set in advance. Intervals come from published standard errors or a model jackknife where they exist.
4. **Discrimination.** Each test names what it separates: base data, mapping of people to coverage, price response, the income gradient, timing and inertia, or rules.
5. **Both models.** Every test reports v0.1.10 and v0.2 side by side. Where a test has not been run on a model, the scorecard says "not run".

## Battery

The source of truth is `results/validation_scorecard.csv`. `choice_model/validation_v2/render_scorecard.R` renders it to `validation_scorecard.html` in the repository root.

| Family | Tests | v0.1.10 | v0.2 |
|---|---|---|---|
| Baseline levels | CMS PY2024 stock mix (FPL, age, tier); ACS age at 400%+; state and FPL mix against OEP; uninsured against ACS; ESI against MEPS-IC; Medicaid against CMS-64; CBO February 2026 coverage baseline | D34 stock and ACS tests run | Wave 1 (stock), wave 2 (ACS); rest planned |
| Behavior in the cross-section | Take-up by state and rating area against premiums; age gradient (Tebaldi) | Not run | Age gradient in Tier 1 (diagnostic) |
| Historical backcasts | 2026 expiration (D80, OEP contrast, state contrast); silver loading; ARPA entry (ACS 2019–2022); unwinding; reinsurance waivers; mandate penalty | D34 expiration, state and ACS-size tests; Tier 2 via the comparison driver | Tier 2 run; wave 1 (expiration, state) |
| One year forward | 2023→2024, 2024→2025 forecasts | Not run | Planned; base files needed |
| Prospective | D81 2027 Marketplace, individual market and work requirements; full-year 2026 effectuated | Not entered | Frozen (D81) |
| Literature elasticities | CommCare, Tebaldi, offer elasticities, child crowd-out | Not run | Tier 1 under D82a |
| Peer models | CBO 60437, 61734, S.3385, H.R. 1834, December 2024 letter; Urban HIPSM 2024 and 2025; ASPE/RAND ARPA; CBO 58313 and 61377; the five Phase 4 debates | D34 and CBO comparison runs | Phase 4 |

## Waves

1. **Wave 1, now.** The CMS stock, state contrast and expiration contrast tests on v0.2, from one 2026 run. Preregistered in `validation_scorecard_d34_wave1_{decisions,expectations}.md`.
2. **Wave 2.** The ACS age test, which needs a cache rebuild. Baseline-level tabulations against ACS, MEPS-IC and CMS-64. The expiration contrast on full-year measures once CMS publishes 2026 effectuated enrollment by FPL.
3. **Wave 3.** One-year-forward forecasts. Silver loading on its own 2017–2018 vintage. A pre-ARPA base. A v0.1.10 entry in the D81 2027 forecast, frozen before outcome data.
4. **Phase 4.** Peer-model comparisons under the memo's Tier 3.
