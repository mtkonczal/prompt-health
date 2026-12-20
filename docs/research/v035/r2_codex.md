# Round 2 | Put employer persistence into v0.3.5 | Codex Astra

**Mike is right about timing.** I set the bar for a structural cost estimate when we can already build a
measured persistence scenario. Ship it now beside immediate adjustment, for permanent and temporary law.
Defer Medicaid model changes. Make the employer time path and a historical test the main new results.

**Why can't we give one causal year-one score now?** Two employers can have identical annual churn.
One reviews every year but has stable tastes. The other rarely reviews and changes readily on review.
Their responses to a common shock differ. A two-wave table identifies transition frequencies.
AFG supplies an own-tax-price elasticity with no observed adjustment horizon. Neither identifies how fast
incumbents react to an outside subsidy. More cross-sectional offer levels and firm deaths cannot distinguish those stories.

## M1. What the data buy

Use a two-state chain for continuing establishments. Let d = Pr(1→0 | 1), a = Pr(0→1 | 0),
r = 1−d−a, and p be the initial offer share. Then p' = a + rp and, for |r| < 1,
p∞ = a/(a+d), p_t = p∞ + r^t(p−p∞). Stationarity requires pd = (1−p)a.
Check that restriction before claiming to match three moments with two transitions.

* [Abraham, Royalty and Drake, Exhibit 1](https://board.coveredca.com/meetings/2016/11-17/Reports%20and%20Research%20Packet%20-%20Final.pdf#page=105)
  ask 2014 private establishments about both years. The **unconditional** shares imply d = 3.45/(46.38+3.45)
  = 6.92% and a = 1.10/(49.08+1.10) = 2.19%. Thus r = .90884. Repeating this matrix gives
  p∞ = 24.05%, far below the roughly 49.8% starting share. Never iterate those raw rates as baseline law.
  Worker-weighted gross shares are 1.50% and 0.73%. Recovering conditional rates needs same-sample starting masses.
* [Vistnes et al.](https://pubmed.ncbi.nlm.nih.gov/28874491/) report conditional d = 14.6%, a = 5.5%
  for ≤50 in 2014–15. Thus r = .799 and p∞ = 27.36%. Verify full exhibits, weights, sampling error and
  larger strata before use. No imputation of a 1,000+ estimate from these small employers.
* With replacement fraction δ and entrant offer probability b, p' = (1−δ)(a+rp)+δb.
  The limit is [(1−δ)a+δb]/[1−(1−δ)r]. Given stationarity and δ>0, implied b must be in [0,1].
  BDS firm-death employment divided by employment is neither a continuing-establishment hazard nor automatically
  the next year's entrant share. Size migration, survivor growth and multi-location firms break that equivalence.
  Under explicit constant-mass replacement and b equal to the policy target, persistence becomes (1−δ)r.
  Keep that as a separate scenario. Do not count closure as an incumbent offer drop.

## M2. Why a switching-cost logit is a different claim

With homogeneous employers and iid unit-logistic shocks, write logit(1−d)=u+Cdrop and logit(a)=u−Cadd.
The gap identifies Cdrop+Cadd in utility units under these assumptions. Any admissible split can be offset by u.
For incumbent index shift h, d(h)=Λ(−u−Cdrop−h), a(h)=Λ(u−Cadd+h).
Without replacement, ∂logit(p∞)/∂h = 2−d−a. Thus even locally the transition index slope needed
to reproduce a stationary logit slope κ is κ/(2−d−a), conditional on the model. Simply inserting κ twice fails.
A finite AFG experiment would require solving the stationary model again. It supplies no separate split.
Persistent unobserved types can generate the entire gap. HISIM2's fixed conditional draws with unchanged payoffs
cannot generate ongoing baseline churn by themselves. BDS ages give weights, not young firms' counterfactual u.
No defensible asymmetric dollars from these pulls alone. Need age-specific transitions, repeated histories,
exogenous cost changes and a model of shock persistence. Reject Craig as a floor and age <2 as an identified waiver.

## Recommended M4 implementation using M1 evidence

**Add an incumbent persistence scenario inside the offer loop.** Use Abraham's pooled r for the all-size
demonstration because its paired cells are observable. First reproduce the paper's exact table in its own universe.
Transport only r. Assume a policy changes the stationary target while preserving the one-year transition contrast.
This is a transparent restriction. It preserves P0, sacrifices exact historical gross flows at 2026 levels,
and gives no basis for calling 1−r an observed contract-review rate. Show Vistnes separately on its own support.

1. At each price iteration compute the full permanent-response P* from the existing private κ and current ΔWbar.
   For target q=P*, use a(q)=(1−r)q and d(q)=(1−r)(1−q). Run the same law with q=P0 for controls.
   Starting at P0, the policy gap x_t = r x_{t−1} + (1−r)(P*_t−P0_t), x_0=0, for fixed cells
   or parallel baseline and reform stocks with the same r. Report gross model flows separately from policy effects.
2. For the constant 2026 population, set P_eff=P0+x_t and use existing clipped conditional drop/gain formulas
   on P_eff versus P0. This is a monotone coupling of the incremental stocks. It does not identify individual
   histories. Preserve public and nonworker freezes. Apply in both R/11 and R/26 including gainers.
   Hold last year's state fixed during price iteration. Commit once per year. Re-solve enrollment, premiums and
   ledger each year. Never smooth total insured gains or dollars via 15_transition.R.
3. At constant prices and permanent shock the fraction realized is 1−r^t. Abraham implies **9.12%, 24.93%,
   61.55%** at years 1, 3, 10, respectively, and 100% eventually. Vistnes implies 20.10%, 48.99%, 89.40%.
   These are offer-stock arithmetic, not coverage forecasts. Keep the old static permanent score as the limit.
4. For a three-year shock use full target while active, then zero direct shock. With fixed prices the residual
   is r^(t−3)(1−r³) times the full gap after expiry. This assumes myopic reversible adjustment. Replace
   offer_temp_mult in this arm only. Show legacy duration discount separately. Never stack both mechanisms.
5. Deliver a ten-step fixed-cohort experiment in real 2026 dollars first. A calendar projection requires tracking
   stable worker keys, entrants and exits, changing weights, and feasible probabilities. Stop on infeasible stocks.
   Test r=0, no shock, expiry, analytical limit, matched AFG residuals, price convergence and annual ledger closure.

## M3. Pull and test now, before inspecting new policy scores

* Archive the two primary papers, [AFG](https://www2.census.gov/ces/wp/2014/CES-WP-14-01.pdf), tables, SEs,
  suppression flags, vintages and hashes. Pull AHRQ MEPS-IC 2008–10 and 2011–16 I.A.2, I.B.1, I.B.2, I.B.2.a
  and state II.B.1/II.B.2. Historical P0 plus κ re-solve is a separate transport check with no timing content.
* [Census BDS API](https://api.census.gov/data/timeseries/bds/variables.html), US total, 2017–22, BDSIFSIZE
  and BDSFAGEIFSIZE, EMPSZFII, FAGE, EMP, FIRMDEATH_EMP, FIRM and flags. Reproduce pooled death ratios
  per docs/offer_temp_mult_derivation.md and age 0/1 employment shares. Disclose 20 versus 25 cut mismatch.
* Freeze Jan 2014 expansion versus through-2016 nonexpansion states, exclude early/late adopters, use 2013
  employment weights, state and year effects, pretrends, state-clustered uncertainty and common size cells.
  Compare employee-weighted workplace offer changes in pp, separately 2014 and 2015–16 as mandates phase in
  ([AHRQ](https://meps.ahrq.gov/data_files/publications/st503/stat503.shtml)). Use existing expansion switch
  only as a reverse-shock stress test. A 2026 repeal is no historical replay. National ACA changes bundle policies.
* Gate promotion on comparable outcomes and independent exposure-response evidence. Already seen national flows
  are inputs. Publish both paths and every miss. Never select r by the backcast or external scores.
  **Risk Mike must accept:** persistent employer differences may make this scenario far too slow. The release
  can quantify that assumption now without claiming the historical transition contrast identifies causal delay.
