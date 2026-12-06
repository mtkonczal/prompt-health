# Phase 4, task 1: offer drops by family income. Expectations, written BEFORE any run

Branch `p4-diag` (from main e1398f8). Nothing in this note comes from a run of the new script. It comes from reading
`output/session15b_t7a_report.md`, `R/11_employer_offers.R` and `hisim2_spec/02_employer_offers.md`. I mark each item
**[repeat]** if it restates a t7a number I expect to reproduce (a check on the new script) or **[new]** if it is a
prediction the t7a tables did not cover. Setting: base year 2026, `cm_params_from_config('choice_model/config/s14.R')`,
permanent offers (`perm_offers`), kappa 2.45e-4, enhanced credits against current law.

## What the code does that drives the answer

1. **Drops are assigned by firm-type cell, not by the worker's own income.** `eo_drop_probs()` averages the change in
   willingness to pay, dW, over a cell (firm size x industry x wage band x state group; pooled where thin), weighted by
   wage percentile (1/3 + 1/3 x percentile), then every holder in the cell drops with d = 1 - P1/P0,
   P1 = logistic(logit(P0) + kappa x dWbar). A high-income worker in a cell dominated by low-income coworkers
   inherits a large dW; his own incentive enters only through the cell mean.
2. **Relative drop is larger where the base offer rate P0 is low.** For small dW, d is about (1 - P0) x kappa x |dWbar|, so for
   the same |dW| cells with low P0 (small firms, low wage bands) lose a larger share of their offers.
3. **|dW| is largest where the credit gain from dropping is largest:** low-income, older, high-premium-state workers.
   Workers with a credit of zero without the offer have dW close to zero.
4. **Firewall above 400% FPL:** the model's worker contribution is flat ($1,530 single, $7,260 family in 2026 dollars) against
   9.96% of income, so every offer above 400% FPL is "affordable" and bars the credit unless the offer is dropped.
   Above 400% the enhanced schedule asks 8.5% of MAGI, at least $5.3k for a single at 400% FPL (15,650 x 4 x 0.085), so the
   required contribution exceeds the worker's ESI contribution at every income above 400%; a drop only pays if the benchmark
   exceeds 8.5% of income.

## (a) The 2.70M permanent offer-losers (workers, 2026)

- **[repeat]** Total 2.70M workers (t7a: 2.70M; the mean drop probability is about 3% per holder).
- **[new] By annual FPL band.** Losers are concentrated below 400%: I expect 65-75% below 400% annual FPL (under 138%: 6-10%,
  138-200%: 12-16%, 200-250%: 9-12%, 250-400%: 28-34%), and 25-35% at 400%+ (400-600%: 17-22%, 600%+: 8-14%). The
  share above 400% is far larger than any income-targeted rule would give, because of point 1: the high-income
  holders in low-wage cells drop at their cell's rate.
- **[new] Drop rate by band.** The average drop probability falls with income: about 4-5% below 250% FPL, 3% at 250-400%,
  2-2.5% above 400%, and below 2% above 600%.
- **[new] Firm size.** Under-100 firms supply the largest loser share relative to their holder share (point 2): about 40-50%
  of losers against 30-35% of holders; 1000+ firms the smallest (25-30% of losers, 40% of holders).
- **[new] Age.** Age is not a cell variable, so the loser age distribution should be close to the holder distribution (within
  about 3 points in every band: 19-34 about 28%, 35-49 about 33%, 50-64 about 38% of holders). A strong test of the cell
  construction; a visible tilt would mean the cell dW is correlated with age through the WTP inputs.
- **[new] Single vs family.** Families (two holders possible) provide 55-65% of loser-workers, close to their holder share.
- **[new] Wage band.** Under $30k: 28-35% of losers (about 18% of holders); $70k+: 20-28% of losers (about 40% of holders).

## (b) The 2.12M above-400% marketplace entrants (by projected FPL, the t7a definition)

- **[repeat]** 2.11-2.12M (t7a: 0.99 + 0.40 + 0.34 + 0.38). 400-599% about 65%; 52-69% aged 50-64.
- **[repeat] Origin.** About 23% (0.49M) come through offer loss and about 77% through household switching; of the switchers
  72% or more previously uninsured or outside (t7a: 1.54M UN or outside above 400).
- **[new] Held ESI.** Entrants who come from ESI with the offer *kept* should be close to zero (under 0.05M, under 3%): the
  affordability firewall bars them at every income above 400%. If this is not near zero, something other than the firewall
  (family SMk, a worker-only offer, an unaffordable family contribution for large HIUs) moves ESI people.
- **[new] Single vs family.** Families 60-70% of above-400 entrants.
- **[new] Firm size.** Offer-loss entrants follow the loser distribution (small firms over-represented); the switchers from
  uninsured have no offer and no firm size, so "no offer" is the largest category, about 70%.
- **[new] Annual income vs projected income.** About 30% of entrants sit in a different band under annual income (t7a);
  annual band 250-400% should hold a non-trivial slice (5-10%) of the "above 400% projected" entrants (subsidy reporters whose
  CMS-calibrated projected income is above 400% but whose annual income is below).

## (c) Workers above 400% FPL with offers: firewall and required contribution

- **[new] Barred share.** 98-100% of holders above 400% (annual and projected) are barred (offer affordable on the model's flat
  contribution). Families with large HIU income relative to the $7,260 family contribution have no exceptions; the 0-2%
  non-barred are reporters (projected income override) or imputed offers.
- **[new] Required contribution vs worker ESI contribution.** Under the enhanced schedule the ratio required/ESI is at least 3.5
  (singles at 400%) and rises linearly in income; median about 6-8 for singles and 1.5-3 for families (family contribution
  is 4.7x the single one). So the "price" of leaving employer coverage for the marketplace is never lower than ESI above 400%.
- **[new] Credit if the offer were dropped.** 35-45% of above-400 holders would have a positive credit without the offer
  (t7a: 44% of non-marketplace people above 400%); positive credits concentrate in ages 50-64, with a mean credit if
  dropped of $4-7k; the other 55-65% have a credit of zero and no incentive (their dW is about 0).
- **[new] Drop probability above vs below 400%:** lower by 25-40%; the 400%+ workers contribute roughly 0.5M of the 2.70M
  losers whose switch to the marketplace is then entrant-eligible (see t7a: 0.49M above-400 entrants via offer loss).

## What would surprise me (to be written up if it happens)

- Above-400 losers above 45% of all losers, or a drop rate that does not fall with income (cell construction dominates).
- A visible age tilt of losers (age enters the cell dW only through WTP).
- Held-ESI entrants above 400% above 0.1M.
- Share of above-400 holders barred below 90%.
- Annual-income band 250-400% over 20% of the "above 400% projected" entrants.
