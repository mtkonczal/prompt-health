# Reviewer R3: reading of the Step 2b decomposition results

Read-only. Sources: `r3_findings.md`, `results/step2b_oep_trim_decomp_2026-12/{step2b_shifters_by_cell,step2b_reads_misc,step2b_holders_by_band}.csv`.
Nothing run by me.

## 0. My own misses, first

My prior put cell reassignment at the center of channel 1 and predicted a D3/D4 residual of 12%-30% of the offers gap.
The result was 100%. The mechanism I listed only as a caveat ("credits still use `fpl_proj`") turns out to be the
whole channel. I also missed on `|dWbar|` (+30% predicted, +50% observed), on A4' (all three outside my ranges) and
on direct entry (too small). I hit on D5 (Step B carries it), mixed households (2.0%) and the sign of channel 4.
On channel 5 I was closer than the lead (it is about 0 and has the opposite sign). All of these should go in the memo as misses.

## 1. Interpretation

**The trim works through price attribution, not cell membership.** Step B raises each enrollee's projected income.
Their current-law credit falls, so their net premium rises. Calibration then has to rationalize the same observed
marketplace choice at a higher price, and it raises the MKT shifter in every cell those enrollees occupy, whatever
the cell definition. That explains why D3 -> D4 reproduces the offers gap. The size fits a price story. The largest
rises are in the family `f_gt400` cell (+$1,700 to +$2,060), where reassigned enrollees lose the whole credit. The
single `f_100_138` shifter falls, because the enrollees left behind there are poorer and get larger credits.

**How it reaches employers.** About 98% of holders keep `fpl_proj = fpl`, so their own credits do not change. Their
no-offer MKT utility rises only through the shifter, so `P(MKT | no offer)` and the ePTC logsum gain both rise. Under
`firm_avg` pooling, `dWbar` rises about uniformly (+40% to +50%) in every annual band. Drops rise about +45% in each
band. In absolute terms they rise most at 400%+, because 60.6M of the 102M holders are there. The 400%+ entrant gain
is therefore inferred taste passed to high-income ESI workers. It is not evidence about who enters at 400%+.

**This is an identification problem, not a coding bug.** The model treats one MKT taste parameter per cell as
shared by enrollees and by ESI holders with the same income. When enrollees are said to buy at a higher price, the
model concludes that everyone in that cell likes the marketplace more. Whether that inference is valid depends
entirely on whether the trimmed enrollees really faced the higher price. That point carries the D70 argument (section 3).

**Other reads.**
- `kappa = 0` still leaves +0.70M entrants and -0.50M dUN. That is the same shifter rise acting on direct entry
  by uninsured and off-market people. I under-weighted it.
- Stayer part $1.22B, against my $2.3B. The `min(m0, m1)` split was not pre-registered. Record channel 2 as
  "not cleanly measured; descriptive split gives $1.2B, below the pre-registered range." Do not claim a hit or a clean miss.
- A4' (150-250) is the same mechanism at smaller scale: the 138-250 shifters rise $600-$920 and `dWbar` +19%.
  No reallocation rule can avoid it, because ANY upward move of reported income raises the inferred price.
- Two-way gains are 0 in every arm. Worth a line, because `p4`'s T2d is inert on ePTC.

## 2. Cheapest discriminating checks (reads only, from the saved `step2b_extract_*.rds`), ranked

1. **Price-attribution test.** For each cell, compare the shifter change A3 -> A4 (and D3 -> D4) with the
   weighted mean change in current-law net premium (benchmark-plan price minus credit, in the utility's dollar units)
   among observed MKT choosers in that cell. If the shifter change tracks the net-premium change (slope near the
   inverse of the MKT choice-probability elasticity term), the mechanism is confirmed. If shifters move where net
   premiums do not, something else is going on.
2. **Holder channel test.** Compute holders' `P(MKT | no offer)` under base and ePTC, and their own ePTC credit, A3
   vs A4, by annual band. Prediction: credit change about 0 for the 98% without `fpl_proj_mkt`; `P(MKT)` up; all of
   the `dW` change comes from `P(MKT)`.
3. **Feasibility read for a "remove" variant** (see section 3). In `v5_notrim`, take the enrollee tax units the trim
   would remove: those whose Step B quantile `q` falls in the excess 100-150% mass, by state group. Report how many
   are Step A relabels versus CPS reporters, and their annual FPL and age mix. This decides whether "remove" can be
   done by reverting relabels with no weight changes.
4. **Direct-entry read.** For D1 -> D2, break dMKT out by cell and prior state (UN / OFF). Prediction: concentrated
   in the 250%+ cells where shifters rose. This confirms that the +0.31M 400%+ gap without offers is the same mechanism.

A new solve is needed only to test the remove variant itself, and that belongs to the follow-on.

## 3. The lead reading: PARTLY AGREE (agree on the conclusion, change the wording and the kappa line)

- **Agree:** keep the proportional trim out of the headline. The 150-250 rule shrinks the effect but does not
  remove it. The 400%+ count gain toward CBO's 3.5M is not validation.
- **Change "calibration artifact" to a conditional statement.** It is an artifact IF the trimmed enrollments did
  not face the reallocated price. The trim's own rationale (improper broker enrollment at $0 premium) says they did
  not. The credit was paid on the reported 100-150% income, and many such enrollees did not choose the plan at all.
  So reallocating them up the income scale is internally inconsistent with the reason for trimming. Say that
  explicitly. Do not call the effect an artifact in general: if the CMS income distribution were wrong because
  enrollees really had higher incomes, then the inference would be legitimate.
- **Change the kappa line.** Do not just flag a refit as the owner's call. Recommend against refitting to absorb
  the trim. Refitting `kappa` to bring v5 back to -3.5M would hide an inflated taste parameter inside the offer
  elasticity, and that would carry into MediKids and the Buy-In, whose `dW` patterns differ from ePTC. If the owner
  wants v5 with any trim, the shifter problem has to be fixed at its source first.

## 4. The Conductor's addendum: is "remove" the right fix?

**Yes in principle, with three corrections to how it is specified.**

1. **Do not drop person weights.** That breaks the CBO population and coverage controls (D39a just fixed the
   population accounting). Phantom enrollees by definition did not report marketplace coverage in the CPS: they often
   do not know they are enrolled. In the base file the excess mostly corresponds to (a) a level target T that
   includes them and (b) Step A relabels that fill T. The consistent "remove" is: lower the 100-150% CMS counts by
   the excess WITHOUT renormalizing other bands, lower the level target T by the same mass, and let Step A relabel
   fewer people. Those people stay off-marketplace (or whatever they reported). No weight changes.
2. **Who is removed decides everything.** Step B maps by annual-income rank. If the removed mass comes from the
   bottom of the ranking (the units that map to 100-150%), the remaining enrollees keep about the same projected
   income, credits do not fall, and shifters do not inflate. Removing at random from the enrollee pool would still
   push survivors up the CDF and recreate the problem at smaller scale. The variant needs a rule that removes from
   the bottom of the map, plus check 3 above to see who those units are.
3. **The scenario side cuts the other way.** Under ePTC the 0% premium at 100-150% is back, and so is the incentive
   for broker enrollment. A base that removes phantoms has no mechanism for them to reappear under the policy, so
   it would understate dMKT and dPTC at low incomes relative to a scorekeeper that expects improper enrollment to
   rebound. I have not checked how CBO 60437 treats improper enrollment; verify before comparing. One more thing to
   verify, not to rely on: whether the 2025 reconciliation law removed APTC repayment caps from tax year 2026. That
   changes the price misreporters face ex post.

**Prediction for a remove variant (if built):** offers lost and 400%+ entrants within +/-0.1M of A3, dPTC within
+/-$1B of A3. If so, "remove" changes the base marketplace level and low-income composition but barely changes
behavior. In that case it is a distributional and level refinement, not a headline mover.

## 5. View on D70

- **Rule now:** no trim in the headline. Reject the proportional trim and the 150-250 trim as headline bases, with
  the reason being the price-attribution inconsistency (section 3), not only the size. Report `v5` (proportional) as a
  labeled sensitivity: "upper bound under the assumption that the trimmed enrollees faced the reallocated price."
- **Headline base:** `v5_notrim` versus `v4` is a separate question (D39a/b, the `hiu` dual draw) that this step does not
  answer. My lean is to run Steps 3 and 4 on `v4` (the gated default) with `v5_notrim` as the structure sensitivity,
  unless the owner wants to promote `v5_notrim` under its own decision.
- **No `kappa` refit** for any trim variant (section 3).
- **"Remove" is a follow-on, not part of D70, and it should not block Step 3.** It needs its own pre-registration, a
  new default-OFF base-file option, check 3 first, and the scenario-side caveat above. Given the prediction in
  section 4, Step 3 results on the no-trim base should not depend on it.
- **D34 stays open.** With the trim out, the 400%+ entrant count goes back to about 2.6M against CBO's 3.5M, and dPTC
  stays well above CBO's range. The memo should say plainly that the apparent improvement came from the trim and is withdrawn.
