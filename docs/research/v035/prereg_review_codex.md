# v0.3.5 preregistration review | Codex Astra

**APPROVE WITH CHANGES.** Keep Option A. Resolve the following before locking and scoring.
I checked the archived Abraham and AFG PDFs, recomputed transitions and BDS ratios, and read the existing
offer and ledger paths. This is a design audit. No policy runs or R tests.

## 1. Anchor and interpretation (§2–3)

* Exhibit 1 checks out. Use the four printed cells directly (sum 100.01 from rounding).
  d = .0692354004, a = .0219210841, r = .9088435155. Years 1/3/5/10 and mean are
  9.12/24.93/**37.99**/61.55/38.63%. Derive r once at full precision for the 1e−12 tests.
* **Block treating Exhibit 2 as observed size transitions.** Exhibit 1 has ~26,400 establishments,
  Exhibit 2 ~21,900 complete cases (packet pp. 105–107). Combining shares assumes conditional size
  composition transports within transition cells. Implied small share is 80.196861/100.01 = 80.19%
  versus 81.03%. Rounding cannot explain this gap. Keep only as an explicitly synthetic sensitivity.
  Recomputed (d,a,r) are (.106944,.020137,.872919) and (.007842,.125130,.867028).
  Bound the 25–99 assignment both ways for Abraham and Vistnes or confine small rates to lt25.
* Label E4 a persistence scenario. Only r transports. Implied transitions a*=(1−r)P*, d*=(1−r)(1−P*)
  discard the original stationary share (24.05% pooled). P_eff is a latent stock. d/g are cumulative
  changes relative to baseline, not annual gross churn. Stable employer types can mimic causal delay.
  AFG Table 3 and BDS rates check out. BDS arm assumes constant mass and replacement at P*.

## 2. Blocking implementation contracts (§3, §5)

* E1/E2 masks and order are sound. Use common raw NOEMP bins before matched size overwrite, exclude
  unknowns before lt25 fallback, and keep imputed P0 fixed across years. Lock masking sample and error metric.
  Use the same holder/gainer update in R/11:552–604 and R/26:682–728. Assert identical keyed support,
  frozen P_eff=P0, untouched M and matched AFG moments. Explicitly restrict 6/7 freezes to unmatched rows.
* **Two passes are not a joint convergence test.** R/11:523,552 and R/26:886,935–951 solve prices
  conditional on the previous offer pass. Preserve E0. For E4 specify outer tolerance, iteration cap and
  stop on failure. I suggest max absolute recomputed d/g change <1e−8 at final prices, cap 100, plus
  all premium, CSR and MBI solver checks. Carry both stocks by stable pid and role, commit once per year.
  Compare r=0 to static with the SAME solver. Isolate any two-pass versus converged difference separately.
* Separate E3 legacy temporary discount, E4 immediate full response and E4 delayed full response.
  At expiry keep the offer loop active under current law. The decay identity assumes P*=P0 after expiry.
  A fresh no-shock start has zero gap. Residual offers after expiry may affect prices and hence P*.
* **Gate E3 separately.** R/18:320–331 classifies starting wages and floors inferred income tax at zero.
  R/18_esi_contrib:177–186 prorates crossings. A flag flip cannot reconcile these. Require a hand-calculated
  crossing test by holder before averaging, separate worker deductions from employer pass-through, and
  isolate low-MTR floor effects. Reconcile all three path calls (:738–740), standard and already-split MBI
  at common 2026 prices. Gate new arithmetic separately to preserve legacy TRUE callers. If unresolved,
  retain legacy fiscal results and label the split sensitivity. Require identical coverage and premiums.

## 3. Stops and directions

* Separate bit-identical legacy E0 (known MBI +1.255e−12 M) from stable-sum certification on identical
  records. Keep strict new accounting limits. Log infeasible CI endpoints without retargeting.
* Require invariance for fixed-offer behavioral checks. Treat 0.5 pp elsewhere as an investigation trigger.
  E1's 0.228M is old-price exposure. E2 and E4 ranges are forecasts only. The 91% reduction applies
  mechanically to fixed-target permanent drops, never to total ESI or discounted temporary comparisons.
* Age gradients cannot reject r without entrant offers, selection and cohort assumptions. Report descriptively.
  Freeze the state list and suppressed cells. Use 2012–16 for the stated DiD or censor later adopters after 2016.
  No historical result or comparator may choose an arm.
