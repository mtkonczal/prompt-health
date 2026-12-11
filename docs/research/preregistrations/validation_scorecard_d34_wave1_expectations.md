# Validation scorecard, wave 1: D34 tests on v0.2 (expectations)

Registered December 11, 2026, before any v0.2 value for these tests is computed. Seen beforehand: the v0.1.10 results, and v0.2's 2025-base Marketplace response (−28.1% overall, −31.4% above 400%, with the largest declines at 150–300% FPL).

**Mechanisms.**
- **Composition.** Who is in the enhanced-credit stock comes mostly from the CPS base and the calibration, not the demand parameters. The v6 base, like v4, puts about twice CMS's share of Marketplace enrollees above 400% FPL (14.4% against 7.0% in OEP 2025). This is a CPS income-concept and reporting issue that both models share.
- **Response.** The size of the response comes from the demand parameters and the utility form. v0.2's response is flatter across income than v0.1.10's, with smaller declines above 400%. Holding offers fixed removes v0.1.10's offer-driven Marketplace entry, which shrinks v0.2's enhanced-against-current-law change relative to a permanent-offer run.

**Expectations.**

| Endpoint | v0.1.10 registered result | v0.2 expectation | Mechanism |
|---|---|---|---|
| P1 share 400%+ | 18.9%, fail | Fail high, 12% to 18% | CPS high-income composition, shared |
| P2 share 55–64 | 22.0%, pass | Pass | Age structure from data |
| P3 Bronze share at 400%+ | 78.6%, fail | Fail high, less extreme than v0.1.10 | Unsubsidized tier choice; low confidence |
| S1 national ratio | 2.21, pass | Pass, R between 1.6 and 2.6 | Static full-year response against February paid enrollment |
| S2 cross-state slope | Inconclusive | Inconclusive | Weak cross-state signal, TX and FL leverage |
| E1 400%+ selections | R 1.44–2.49, pass | Inconclusive, interval crossing 1 | v0.2's flatter, smaller response above 400% |
| E2 total selections | R about 6.3, fail high | Fail high, R between 4 and 7 | Static response against selections that miss non-payment |

Overall: the same pattern as v0.1.10 on composition (P1, P3 fail; P2 pass) and on totals (S1 pass, E2 fail high). It differs above 400%, where v0.2 is weaker than v0.1.10.
