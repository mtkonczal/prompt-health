# PROMPT v0.3.5 | Round 1 cross-review | Codex Astra

19 December 2026. I read all four Round 0 files and checked the disputed code paths. No model or tests run.
**Proposed consensus** after t64's concessions and Opus's E1–E5 review is a release about whose employer can respond.
Keep household utility, shifters, β, η, μ, the temporary multiplier and the matched-private AFG experiment locked.
The headline still assumes frictionless permanent adjustment. Annualized steady-state effects are not year-one forecasts.

## 1. Employer package

**Primary sequence.** Reproduce R3c, retain R3b for comparison, then add each change below separately.
Use actual modeled holders and candidate gainers by pid, never the inventory's broader offer proxy.
Keep matched workers and V10 untouched. Attach PEMLR to both unmatched paths. Preserve weights and household choice.
Apply identical rules in 11_employer_offers.R and the separate MBI loop in 26_medicare_buyin.R:689–710.

1. Freeze unmatched PEIO1COW = 0 AND PEMLR in {5,6,7}. Set P1 = P0 and d = g = 0.
   I add disabled NILF to my earlier rule because the criterion is absence of a current employer.
   The three rows in unmatched_other_holders_profile.csv sum to 3.046M holders and 0.228M lost offers under v0.3 permanent ePTC.
   These are exposures at old prices. Leave COW 0 with other statuses and COW 8 unchanged and tabulate separately.
2. For unmatched COW 4/5 use matched private donors. At each pass take worker-weighted means of their already pooled
   ΔWbar and firm P0 separately for holders and gainers, by common NOEMP size, expansion group and wage band.
   Drop wage, then geography if fewer than 30 donors (existing offer_min_cell_n). Use size only as final supported cell.
   For unknown size or unsupported cells retain legacy values and report weighted mass. Never insert recipients into M.
   This is imputation beyond the earnings screen. Show signal alone then donor P0, holding κ fixed. Check prediction by
   masking matched recipients near the earnings cutoff and excluding their own signal from the donor benchmark.
3. **Owner choice.** Keep unmatched 6/7 responsive as in V10 for continuity, publish a joint freeze plus separate 6 and 7 contributions.
   Both are extrapolations. Incorporated and unincorporated self-employment do not establish absence of paid employees.
   Do not assign a small-firm mean drop probability that could produce drops even at zero shock.

**P0 ruling.** Adopt Opus's employee-weighted concept as the preferred measurement, with a mandatory separate sensitivity
and κ re-solve this release. Keep I.A.2 in the reference until eligibility and workplace transitions are distinguished.
I.B.2 and I.B.2.a are present in ic25_ia_g.pdf, absent from offer_margins.csv. Extract estimates, flags and SEs.
At 1,000+, 96.3% × 80.9% = 77.9% eligible among all workers. Selected CPS eligibility is 82.3%.
For <10 workers I.B.2 is 30.9% against CPS eligibility of 37.0%. Eligibility cannot exceed workplace offers in a common universe.
That reversal makes mechanical raking especially risky. Neither a 99% target nor a new upper clip follows.

* Bridge all private workers → offering workplace → personally eligible → modeled holder by size, hours and earnings.
  Explain 98.15M / 84.53M / 77.47M. Never fit their difference. Report the eligibility assumption for candidate gainers.
* Swap I.A.2 for I.B.2 in comparable national, industry and low-wage inputs. Hold seed, M, rank mapping, shrinkage
  and clipping fixed. Show residual means and clipped mass. No simultaneous recentering. Print old-κ decomposition,
  then solve all three AFG moments for the scored sensitivity. Report both signs, including an offer-increasing shock.
* E1 is persuasive at cell means. E2 cancellation requires proportional policy and AFG signals within the relevant
  weighted groups. Clipping, crosswalk overlap and covariance defeat general invariance. No guaranteed gain increase.
  Ratios of mean 1−P0 and mean drops alone cannot attribute the unmatched excess to P0.
* **Drop the vintage rung from v0.3.5.** Missing 2008–10 tables aside, historical P0 with 2026 CV and workers
  confounds transport and link curvature. Revisit with historical composition and tax prices. [AFG](https://www2.census.gov/ces/wp/2014/CES-WP-14-01.pdf)
  did use employee-weighted establishment logits. Its marginal elasticity differs from our finite holder experiment.

**Large firms.** Retain the three slopes. Vary the pooled 500+ target to −0.215212 and −0.030188 from tier1_target_spec.csv,
re-solving jointly with the other targets fixed. Report implied 1,000+ responses and any infeasible endpoint.
These are pooled-target sensitivities. Separately set κ1000+ = 0 with other slopes fixed and display the broken AFG residual.
No zero estimate from Gruber–Lettau, monotonic restriction, or outside-model calibration.

**Mandate appendix only.** Show zero-trigger and triggered (a), capped (b), group/member and FT/FTE distinctions
using the [IRS rules](https://www.irs.gov/affordable-care-act/employers/employer-shared-responsibility-provisions) and Round 0 formulas.
M samples peers with replacement. It cannot establish monthly legal liability. A constant avoided payment cancels exactly.
Unchanged law can still change PTC receipt and thus exposure. No surplus or ledger entry.
Compare illustrative no/full-perception changes in worker availability to [Lennon](https://www.conorjlennon.com/SEJ%20Employer%20Mandate.pdf)
only after matching size, years, contrast, historical penalties and dollar basis. Otherwise show the mismatch explicitly.
Do not invert a DiD for ρ. Equal valuation, incidence, eligibility and trigger probabilities all enter that inversion.

## 2. Non-employer scope

* Fix 21_v03_heldout.R:60 with 0.01 × (C[SMkS] − C[Sk]) for k = 1,2. Test zero net Silver and unchanged ESI.
  Publish both seven-bin series. Expect weaker or unchanged substitution, with no recalibration.
* W19 CMS 2025→26 state PUF selections on common geography, ages 0–17, 18–25, 26–34, 35–44, 45–54, 55–64.
  Reconcile suppressed and 65+ counts separately. Distinguish selections from effectuations. Retire Saltzman as a test.
  D34 A1 actually uses **≥400%** annual FPL, ages 50–64 among under-65 direct purchasers, ACS 2023+24 versus MKT+OFF
  (d34_v02/acs_age_test_v02.R:32–58). Preserve weights and uncertainty. Add strict >400 separately. Prior ACS results were seen.
* Audit ledger_esi_budget_split = TRUE as a fiscal-only rung. Keep default pending reconciliation. 18_ledger.R:320–331
  uses starting wages and floors inferred federal tax at zero. 18_esi_contrib.R:177–186 handles crossings.
  MBI already forces TRUE (:1038), while 18_ledger.R:738–740 omits the switch. Test below, across, above, missing,
  dual holders and low MTRs. Reconcile offsets and totals across paths before any default change.
* Arkansas 72.2% is aggregate net Medicaid loss divided by applicable AR adults 30–49, not observed reporting exits.
  run_historical_tests.R:49–82,106–145 draws procedural cases before restoring other ages. Test exact restoration including
  prior PTC bars. Show weighted and raw applicable, enrolled, exempt, reporting, denied and lost counts and period.
  Verify Sommers' denominator before grading. Keep the annual proxy labelled CPS.
* MediKids stays ungraded. Inventory v6 child duals are 1.485M reported + 4.819M imputed. Reconcile to observed-alternative
  targets (09_family_calibrate.R:275–285), fitted g, EF/EPO/ECD flows, child count, premium and OOP differences.
  Separate +21.23M any-source Medicaid from about +20.4M incremental duals. No credit, availability or shifter change.
* Run mbi_lambda {0.1,0.5} separately, classify orphan tests, document run_projection.R drift, recover wealth-fit and PO
  provenance or flag assumptions. Trace MBI +1.255e−12 M with row checks and stable summation. No residual plug.

## 3. Release gates and v0.4

Lock sequence and failed-arm reporting before scores. Require off-switch fixtures, unchanged household moments,
AFG relative error <1e−4 for calibrated arms, no-shock identity, zero solver caps, conservation <1e−12 M and ledger
residual <1e−9 B on all six. Separate legacy exceptions. Require invariance where offers are fixed, investigate other shifts.
Report lost and gained offers, voluntary exits, coverage, premiums and fiscal lines. PO insured may move farther above peers.

Defer mandate scoring, switching costs and shock dispersion, Calvo, Bellman, renewal and billing, SIPP and unwinding,
plan menus and multi-insurer nesting, ECD and family scaling, budget screen, high-income β and uninsured cash costs,
network prices, generosity, risk selection and wage incidence. Raw BDS and SIPP are absent and union coverage incomplete.
Reject ad hoc γ, carrier or employee costs as termination bounds, plan cloning and a duration-based utility bonus.

**ACA gate.** Require an independent outside-option test design before adopting friction. A descriptive 2013–15 check
is feasible with new tables ([AHRQ Brief 492](https://meps.ahrq.gov/data_files/publications/st492/stat492.shtml)).
Separate 2013→14 and 2014→15 by size, freeze weights and pretrends, distinguish gross flows from net workplace offers.
A historical simulation needs a pre-reform base, policy bundle, staggered mandate, labor composition and timing.
Published trends are already seen. Reserve unused contrasts or another episode. No pass/fail on bundled national stability.

## 4. Five decisions for Mike

1. Ship with permanent adjustment still frictionless? **Yes**, label timing and publish mandate exposure only.
2. Freeze unmatched self-employed owners? **Keep V10**, show the freeze alongside it.
3. Promote I.B.2 immediately? **Separate arm**, pending the eligibility bridge and gain-side validation.
4. Publish MediKids as a policy estimate? **Diagnostic appendix only**, with all outcomes visible.
5. Require a full 2014 replication before any friction research? **No**, require independent evidence before adoption.
