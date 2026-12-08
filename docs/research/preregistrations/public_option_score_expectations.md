# Public option score: expectations (D28)

December 8, 2026. Registered with `docs/research/decisions/public_option_score_decisions.md`, before any reported run; revised before registration after adversarial review. Every figure is built from the exploratory 2026 smoke listed there as already seen, carried forward by the mechanisms stated. A result outside a range is a miss to explain, not a reason to change a parameter.

**What is tested.** The smoke ran the no-offer arm, so the tested numbers are no-offer increments (`po_enh` - `perm_hh`, `po` - `baseline`) in CY2028, and the decomposition shares. Window totals and the offers arm are reported with expectations but labeled **not a test**: the ranges are too wide, or the comparison was never seen.

## Enhanced pairing, current-law statute

**Mechanism.** The public plan is priced about 17% below private plans. It saves federal money through four channels: (1) the benchmark falls to the lowest private silver (about -2%); (2) private insurers cut prices through provider rates (rho 0.25, about -5.5% on private premiums); (3) people at zero net premium who move to the cheaper public plan have their credit capped at its lower premium; (4) workers who decline ESI for the unsubsidized public plan raise taxable wages under the fixed-compensation convention. A small Medicaid saving comes from the same kind of switching. New enrollment works against all of it. The public-to-private price ratio falls about 1.4% a year (Medicare-linked rates grow more slowly), so the price gap, the switching and the enrollment cost all grow faster than premiums.

Tested (no-offer arm, CY2028):
- **Convention saving: $26B (range $18B to $34B) at lambda 0.25; lambda 0.5 within 10% of lambda 0.25.** The 2026 static saving is $23.4B; nominal growth and the falling price ratio add about 12% by 2028; the aligned path's smaller marketplace is the low end.
- **Bound saving (ESI decline and Medicaid removed): $15B (range $9B to $22B).** In 2026 those two lines were $9.6B of the $23.4B.
- **Decomposition, forward order, as shares of gross savings** (2026: $31.6B gross): private price response 25% to 40%; plan mix cap 22% to 35%; ESI exclusion 18% to 30%; benchmark rule 7% to 15%; Medicaid 3% to 10%. Enrollment cost 20% to 35% of gross savings.
- **Coverage:** insured +1.5M to +2.5M against enhanced alone; public enrollment 15M to 19M at lambda 0.25, 11M to 14M at 0.5 (2026: 18.7M and 13.7M).
- **Benchmark:** effective benchmark -8% to -9% against enhanced alone.
- **Leakage counts:** persons leaving still-offered ESI 1.5M to 3.0M; leaving Medicaid for the public plan 0.1M to 0.4M.

Not a test:
- Offers arm (`po_enh_offers` - `perm_offers`): convention saving within $6B of the no-offer arm's. More employers drop offers when the nongroup market improves; the drops add exclusion revenue and marketplace credits in proportions the smoke did not show.
- FY2028-35 convention saving about $255B ($150B to $330B): CY savings growing 7% a year, FY2028-35 = CY2028-34 + 0.75 CY2035. The saving should grow every year; a flat or falling path is a miss, because the price-ratio drift is built in. The enrollment cost line should grow at least as fast as the saving.
- Benchmark widening to -10% to -12% by 2035.

## Current-law pairing, current-law statute

**Mechanism.** The same channels on a smaller credit base: current-law credits are smaller and fewer enrollees pay zero, so the plan-mix cap is much smaller. The enrollment cost is larger relative to the savings: without enhanced credits more people face a high net price, so the public plan's discount brings in more new enrollees, many of them subsidized.

Tested (no-offer arm, CY2028):
- **Convention net change: -$3B (range -$12B to +$6B); sign uncertain.**
- **Bound net change: +$5B (range -$5B to +$14B); likely a net cost.** The ESI decline and Medicaid savings ($6B to $11B together) are removed.
- **Decomposition:** enrollment cost the largest single line; plan-mix cap less than half its enhanced-pairing size; benchmark rule plus price response the largest saving.
- **Coverage:** insured +2.5M to +4.0M against current law, larger than in the enhanced pairing. Public enrollment 12M to 18M at lambda 0.25, 9M to 13M at 0.5.

Not a test: FY2028-35 convention net about -$30B (range -$110B to +$50B; spans zero).

## Alternative statute (po_benchmark)

**Mechanism.** The credit is pegged to the public silver premium wherever it is lower, about 15% to 20% below private silver. Every subsidized enrollee's credit falls by that amount; people who stay in private plans pay the difference. The public silver CSR load sets every credit.

- **Public-to-private silver load ratio 0.80 to 1.00** (smoke before fix C: 0.259 / 0.287 = 0.90; fix C raises the private load).
- **Enhanced pairing convention saving roughly twice the current-law statute's:** CY2028 $45B to $70B at wedge 0. The 0.05 wedge raises the public silver premium and cuts the saving by 15% to 30%.
- **Insured gain smaller than under the current-law statute** by 0.5M to 1.5M; it may fall for subsidized private enrollees above 250% FPL.
- **Current-law pairing:** a net saving under both definitions (CY2028 convention $15B to $35B).

## Diagnostics

- Public share of nongroup persons 50% to 70% at lambda 0.25 and 40% to 55% at 0.5, higher off exchange; highest among older enrollees, who face the largest dollar gap under age rating.
- Relative risk of the public pool on standard claims 1.00 to 1.05 (2026: 1.023): older enrollees.
- Every headline run converges.

## What would surprise us

- A current-law-pairing bound saving above $5B in CY2028: the benchmark and price-response channels would be larger on current-law credits than the smoke suggests.
- Public enrollment under 8M at lambda 0.25.
- A saving that falls over the window.
- Any nonzero backstop at wedge 0: impossible by construction, so a bug.
- Leakage counts near zero: they would contradict the 2026 diagnostic and point to a change in the choice code.
