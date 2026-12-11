# Validation scorecard, wave 1: D34 tests on v0.2 (results)

December 11, 2026. Preregistered in `30be5ef` (`validation_scorecard_d34_wave1_{decisions,expectations}.md`). This uses the locked v0.2 config, unchanged, and no parameter, band or status of record changed.

**Run.** One shared run, `06_d34_person_level_2026.R`: 2026 v6 base, calibrated on current law, enhanced solved with offers fixed, 68 seconds. The person table reconciles to `market()` within 2.0e-14 relative under both arms. Marketplace is 14.634M under current law and 20.112M under enhanced, modeled only; adding the 0.584M held constant gives 15.218M.

**Ports.** The CMS-side code is copied from tag `6aee801`. Only the model-input section and the old v0.1.10 total guard changed, and every changed line is tagged `# PORT:`. Rerunning the ported scripts on the v0.1.10 trace reproduces the registered v0.1.10 results exactly. No plumbing fixes were needed. Curated tables are in `results/validation_v2/d34_v02/`.

**Not blinded.** The v0.1.10 results and v0.2's 2025-base response by income were seen before registration. v0.1.10 let employer offers respond and v0.2 holds them fixed, so the two columns differ in estimand as well as model.

| Endpoint | Band | v0.1.10 | v0.2 | Expected for v0.2 |
|---|---|---|---|---|
| P1 share of stock at 400%+ (CMS PY2024 7.3% [5.4, 11.2]) | ±5 pp | 18.9%, fail | 16.7%, +5.6 to +11.3 pp, **fail** | Fail high, 12% to 18%: hit |
| P2 share aged 55–64 (24.4%) | ±5 pp | 22.0%, pass | 22.1%, −2.3 pp, **pass** | Pass: hit |
| P3 Bronze share at 400%+ (58.9% [46.4, 68.1]) | ±5 pp | 78.6%, fail | 63.3%, −4.8 to +16.9 pp, **inconclusive** | Fail high: **miss** (better than expected) |
| S1 ratio of model to observed paid decline, 40 states (13.2%) | [1, 3] | 2.21, pass | 1.89 [1.82, 1.96], model 24.9%, **pass** | Pass, 1.6 to 2.6: hit |
| S2 cross-state slope | [0.33, 1.0] | 0.467 [0.10, 0.83], inconclusive | 0.454 [0.07, 0.84], F 65, **inconclusive** | Inconclusive: hit |
| E1 400%+ selections (25.0% to 43.2%) | [1, 3] | R 1.44 to 2.49, pass | model 41.3%, R 0.96 to 1.65, **inconclusive** | Inconclusive: hit |
| E2 total selections (4.9% to 5.0%) | [1, 3] | R 6.28 to 6.40, fail high | model 27.2%, R 5.5 to 5.6, **fail high** | Fail high, R 4 to 7: hit |

The stock test needs all three endpoints to pass, so it fails overall in both models.

**Sensitivities, no verdict.**
- With the 2025-base Backcast 1 file: E1 R 0.73 to 1.26, E2 R 5.65 to 5.76.
- Maine stays excluded as registered (v0.2 expects 44.6 enrolled CPS persons). RI (43.4) and KY (44.2) are also below 50 but stay in, because the registered rule names only Maine.
- The archived state script has no TX and FL leverage check, so none was produced.

**Pattern.** v0.2 repeats v0.1.10 on every endpoint except two:
- **Composition is shared.** Both stocks carry about twice CMS's share above 400% FPL.
- **Totals overshoot is shared.** Both models' declines are about 2× February paid enrollment and 5–6× OEP selections.
- **Bronze at 400%+ (better for v0.2).** Bronze choice above 400% is less extreme (63% against 79%), moving P3 from fail to inconclusive.
- **400%+ response (worse for v0.2).** The response is smaller (41% against 62% on the 2026 base), moving E1 from pass to inconclusive.

Six of seven expectations hit. The miss (P3) went in v0.2's favor.
