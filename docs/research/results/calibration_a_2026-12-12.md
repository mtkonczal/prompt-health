# Calibration A results (D85, roadmap Step 4)

December 12, 2026. Registered in `ab8fb02` ([decisions](../preregistrations/calibration_a_decisions.md), [expectations](../preregistrations/calibration_a_expectations.md)); locked in `16c4529`; 2027 forecasts frozen in `06c28ba`. Run from `352a918` on L's model version (`d42e96e` code, L fixture passing). Files: [`results/validation_v2/calibration_a/`](../../../results/validation_v2/calibration_a/).

## The fit

The search reproduced L's Backcast 1 (−26.4605%) and found one bracket, [20, 30]. **A's β is 25.0107547397275**, against L's 58.0942. Backcast 1's individual-market change is −18.00002% (target −18.0; KFF's own levels give −18.65%, a gap recorded in the decisions file). The registered expectation was a root between 2 and 30, most likely 15 to 30.

| β | 5 | 10 | 20 | 25.01 | 30 | 40 | 50 | 58.09 (L) |
|---|---|---|---|---|---|---|---|---|
| Individual market (%) | −5.3 | −9.4 | −15.6 | −18.0 | −19.9 | −22.9 | −25.1 | −26.5 |

The response is concave in β and near zero as β approaches 0. Per unit of β it falls from about 1.05 pp (β 0 to 5) to 0.22 pp (β 40 to 50). A straight line through β 5 and 10 puts the β-independent part at about −1 pp; the expectations' −17.7% was far too large.

## A next to L (band status shown, not graded)

| Moment | Band | L | A |
|---|---|---|---|
| CommCare (%) | −27 to −24 | −27.00 | −15.84 (outside) |
| Tebaldi overall (%) | −6.68 to −4.68 | −5.00 | −3.22 (outside) |
| Age gradient (pp) | > 0 | 1.78 | 1.25 |
| Offers, under 50 / 50–499 / 500+ | | −0.814 / −0.262 / −0.123 | −0.804 / −0.255 / −0.118 (all in band) |
| Worker ESI take-up | −0.10 to −0.03 | −0.085 | −0.049 |
| Child crowd-out | 0.25 to 0.55 | 0.540 | 0.525 |

| Backcast (%) | Band | L (D89) | A |
|---|---|---|---|
| B1 individual market | −22 to −10 | −26.46 | −18.00 (fit) |
| B1 Marketplace | | −28.14 | −19.59 |
| B1 Marketplace above 400% FPL | −55 to −35 | −31.27 | −22.70 |
| B1 bronze / silver / gold (pp) | | +10.52 / −7.11 / −3.41 | +8.07 / −5.86 / −2.21 |
| B2 Marketplace 250–400% FPL | 8 to 14 | +51.70 | +33.06 |
| B2 bronze / silver / gold (pp) | | −13.68 / −14.11 / +27.78 | −7.57 / −11.20 / +18.77 |

## 2027 forecasts (A frozen and graded; new L ungraded)

| Forecast | Old L (frozen, graded) | New L (ungraded, D89) | A (frozen, graded) |
|---|---|---|---|
| Marketplace, millions | 14.53 | 14.58 | 14.68 |
| Individual market, millions | 17.73 | 17.79 | 17.68 |
| Same universe, 2026 level (MKT+OFF) | 18.49 | 18.56 | 18.27 |
| Work-requirement loss, IA / MT / NE (%) | −40.2 / −35.1 / −34.1 | −40.5 / −33.4 / −33.6 | −41.2 / −33.7 / −34.3 |

## Against the registered expectations

- **Met:** β (25.0, in the 15 to 30 range); CommCare outside its band at −15.8 (expected −12 to −17); Tebaldi −3.2 (expected −2 to −3.5); a positive age gradient; Marketplace above 400% weaker than L's and further from its band; Backcast 2's 250–400% response down from +51.7% but still far above its band; smaller metal shifts; work-requirement losses within 1 pp of new L's (0.7, 0.3 and 0.7 pp).
- **Missed:** offer moments were expected to move away from their targets; they moved about 0.01 and stayed in band. A's 2027 individual-market stock was expected above new L's; it is 0.11M below. Marketplace alone came in above as expected (+0.09M). Noted after the fact and not scored: A's decline from its own 2026 level is smaller (−3.2% against −4.1%), which is consistent with the stated mechanism. A's 2026 level is lower (18.27M against 18.56M). Each calibration is solved at its own β, and the calibrated 2026 base does not reproduce the same modeled MKT+OFF total under both. The 0.29M gap is in the modeled part, 0.26M of it off-exchange (A 15.23M Marketplace and 3.03M off-exchange; new L 15.27M and 3.29M); it has not been decomposed.
- **Wrong in the expectations' reasoning:** the expectations put a 40% chance on no solution, citing a β-independent part of the response near −17.7%. The trace puts it near −1 pp, so that worry was overstated.
