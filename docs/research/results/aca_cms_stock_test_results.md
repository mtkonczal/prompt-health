# D34 held-out stock test: PROMPT's enhanced-credit marketplace vs CMS PY2024

December 7, 2026. Protocol: `docs/research/decisions/aca_cms_stock_test_decisions.md` and `docs/research/preregistrations/aca_cms_stock_test_expectations.md` (commit `8bc11c7`). Outputs: `results/aca_ptc_reconciliation/cms_test/`. **Provisional:** the Reviewer has not yet ruled on these results (usage limit); the Final Reviewer was retired before signing off on the protocol.

## Result: stock test FAILS (2 of 3 primary endpoints)

| Endpoint (PY2024, held out) | CMS point [worst-case bounds] | PROMPT (enhanced, CY2026) | Model minus CMS | Verdict (±5 pp) | Pre-registered expectation |
|---|---:|---:|---:|---|---|
| P1 share of selections at or above 400% FPL | 7.3% [5.4%, 11.2%] | 18.9% | +7.7 to +13.5 pp | **Fail** | Fail high or inconclusive: hit |
| P2 share aged 55-64 (of 0-64) | 24.4% | 22.0% | -2.4 pp | Pass | Within 5 pp: hit |
| P3 bronze share within 400%+ | 58.9% [46.4%, 68.1%] | 78.6% | +10.6 to +32.3 pp | **Fail** | Fail high: hit |

Replications: PY2022 P1 inconclusive (+4.8 to +12.9 pp), P2 fail low (-6.3 pp); PY2023 P2 fail low (-5.4 pp). PY2025 (not held out) matches PY2024: P1 fail, P2 pass, P3 fail. Not computed because of `NR` cells: PY2022 P3, PY2023 P1 and P3.

## What it means

- **PROMPT's enhanced-credit marketplace has too many high-income enrollees.** Even if every enrollee with unknown income were at or above 400%, the observed share is 11.2%, against the model's 18.9%. The model's reform stock holds 4.03M people at or above 400%; the PY2024 point share applied to the model's 21.3M stock would be about 1.6M. Part of the gap is vintage (2026 benchmarks are higher than 2024, which raises credits and entry above 400%), but a price difference of that size is unlikely to explain a 2.6-fold share.
- **High-income enrollees in PROMPT buy bronze far more often than observed.** This does not raise the credit directly (the plan-premium cap rarely binds above 400%), but it signals that high-income plan preferences are misspecified, and it makes entry look cheaper to those enrollees than it is.
- **Overall age mix is fine.** The age excess found in the trace is specific to high-income entrants. OEP files have no age-by-income table, so that part cannot be tested here.
- **For D34.** Combined with the trace, the leading explanation is now a high-income **entry response that is too large and too old**, rather than a credit formula error. That cuts against treating CBO's 400%+ entrant count (3.5M, larger than PROMPT's 2.51M) as the benchmark to match: an observed enhanced-year stock is a stronger standard than another model's projection. A stock test cannot measure the response itself; the 2025-2026 expiration contrast (`choice_model/validation/oep_2025_2026_change.R`, not held out, first-year data muted by auto re-enrollment) is the next place to look.

## Deviations from protocol (Conductor rulings, disclosed)

1. Replication-year `NR` cells: endpoint marked "not computed", with no imputation and no states dropped. The primary year had none.
2. PY2024 P3 bounds: three metal rows report `FPL_OTHR` as `NR`; their unknown-income share was set to the residual of the eight reported band shares, floored at zero. Point estimates do not depend on this, and P3 fails at both bounds.

## Not established

The size of the high-income behavioral response; the age of high-income entrants; credit per enrollee by income (no CMS table exists). No parameter or default changes from this test. D34 stays open.
