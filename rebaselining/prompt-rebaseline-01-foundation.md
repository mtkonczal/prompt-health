# PROMPT rebaseline · Phase 1

## Foundation and priority bug fixes

**Phase 1** · [Phase 2](prompt-rebaseline-02-structural-core.md) · [Phase 3](prompt-rebaseline-03-calibration-and-backcasts.md) · [Phase 4](prompt-rebaseline-04-triangulation-and-release.md)

Source excerpts follow the phases in Part II, §5 of the [original memo and bibliography](prompt_rebaselining.md). The memo estimates 2–3 days for this phase.

## Exit gate from the memo

All unit tests pass in both C and UTF-8 locales; test\_proj\_align\_delta.R matches to \<1e-12; test\_po\_report.R confirms family po\_delta scales with member count and voluntary-ESI ledger gain equals \$0 at default esi\_decline\_passthrough \= 0.

## Owner decisions in the memo

Because the repository is private and unreleased, you have full freedom to reset legacy rules. Before instructing your coding AI to execute Part II, confirm your call on these seven questions (recommended defaults appear in bold):

> 1. **Retire Legacy Presets and Bit-Identity Locks?** Archive p2, s14, p4s14, and d72 on a frozen git tag (archive/v0.1.10-d72) and drop legacy bit-identity checks on v0.2-rebaseline in favor of unit tests plus elasticity and backcast tolerance gates? *(Recommended: **Yes**—preserves complete reproducibility via git history while unblocking root fixes.)*  
> 2. **Promote 2021 Expected Log Utility to Default?** Make **2021 Expected Log Utility \+ SCF Wealth Caps \+ Exact-CV Employer WTP** the production default, keeping 2019 linear CARA strictly as a structural sensitivity arm? (Recommended: **Yes**—required to get income gradients right and align with HISIM2’s 2021 framework26.)  
> 3. **Shift Primary Multi-Year Scoring From aligned to Statutory drift?** Because annual CBO marketplace alignment (cst) inflates Base R to 1.117 in 2028 and masks statutory eligibility rules like Sec. 713012, should v0.2 encode P.L. 119-21 explicitly in proj\_inputs() and make **structural demographic/macro/statutory drift** the primary policy-scoring mode, reserving CBO-aligned mode for diagnostic sensitivity? *(Recommended: **Yes**—avoids artificial risk-pool distortions in 2027–2029.)*  
> 4. **Zero Out Voluntary-ESI Wage Pass-Through in the Ledger?** Default 18\_ledger.R to **0% wage pass-through on voluntary declines of still-offered ESI** (retaining 100% pass-through exclusively on firm offer drops, with a sensitivity knob esi\_decline\_passthrough \= 0.0 / 0.5 / 1.0)? *(Recommended: **Yes**—eliminates the \-\$7.7B phantom revenue issue at the root and retires the ad-hoc "Bound net" workaround.)*  
> 5. **Add Probabilistic Rating Areas Now?** Should the AI implement **probabilistic within-state rating-area assignment** (joining exchange\_py2026\_rating\_areas.csv to CMS county OEP weights, plus major SBM rate tables for CA, NY, PA, NJ, WA, MA) in Phase 2, or defer substate pricing until v0.3? *(Recommended: **Build probabilistic rating areas for HealthCare.gov states now**—takes 1–2 days and materially sharpens Public Option benchmarks and 400%+ credits; layer in full SBM scraping in v0.3.)*  
> 6. **Include an Employer-Open Public Option?** Should v0.2 model **both** a nongroup-only public option and a **small-group/employer buy-in public option** (where Urban HIPSM estimates 10× larger coverage gains and $28B–$42B in annual federal savings22)? (Recommended: **Yes**—with synthetic firms in place, adding a small-group public option choice makes PROMPT far more useful in actual congressional debates61.)  
> 7. **Data Staging and External Review Timeline:** Do you already have the **2025 CPS ASEC microdata** and **AHRQ MEPS-IC percent-low-wage summary tables** staged locally (or is your coding AI permitted to download public Census/AHRQ/CMS PUF files), and are you targeting a **think-tank/Hill technical review** first or a **foundation grant pitch**? *(Your answer determines whether Phase 3 runs Backcast 1 on true 2025 CPS microdata immediately or uses a 2025-reweighted 2026 CPS bridge first, and sets the depth of the companion Methods White Paper.)*

## Rebaseline started

The owner confirmed that the original memo governs the rebaseline. The tag `archive/v0.1.10-d72` preserves commit `6aee80176b2ffb8d5437a1f9095cf5443fcb2133` and `v0.2-rebaseline` starts from that commit. The original Git instructions below record the memo's plan. [Current rulings](../DECISIONS.md)

D77 implements owner decision 4. The test for zero voluntary ESI cash-out applies to the employer-funded amount. The separate employee deduction uses the ledger’s national KFF contribution amounts and assumes pretax treatment. Firm offer changes retain full pass-through of employer savings. The default leaves coverage choices and taxable-income inputs in the choice model as they were. [Ledger](../choice_model/R/18_ledger.R) · [Owner ruling](../DECISIONS.md)

Phase 1 advances the methods and reproducibility finish line. [Project state](../PROJECT_STATE.md)

The owner adopted the six recommended defaults under D78 and canceled the archived v0.1.10 public-option batch. D79 adopts the staged 2025 CPS ASEC for the expiration backcast, public MEPS-IC tables for firm calibration, and a technical review before a foundation pitch. [Decision 7 implementation](source-checks.md#decision-7-implementation)

Focused checks passed for the family rebuild, public-option reporting, voluntary employer cash-out, state FMAP accounting, provider prices, BHP and §1332 timing, and matching hashes in C and UTF-8. The v6 scoring configuration enables state FMAPs and the BHP/§1332 proxy, sets the spending scalar to 1, and prices secondary Medicaid coverage for dual-covered children at 25% of the full amount. Public Option and Medicare Buy-In share the provider table. Buy-In prices by observed source. [Configuration](../choice_model/config/rebaseline_phase1.R) · [Foundation tests](../choice_model/tests/test_rebaseline_foundation.R)

The v6 build completed with 275.53 million under-65 civilians and a 7.88 million Social Security area residual. The 2026 drift smoke verified v6 and the new budget lines end to end. The candidate manifest records R, PolicyEngine-US, the working-tree status and 87 verified input hashes. [Builder](../base_file/build_v6.R) · [Population bridge](../base_file/output/population_scope_bridge_v6.csv) · [Manifest](manifest_v0.2.json)

The exit gate passed on December 9, 2026. In each locale, the main suite completed 33 checks with exit code zero and four supplemental checks passed. The family shifter rebuild met the memo’s tolerance, Public Option preference scaled by covered members, and voluntary ESI waivers produced zero employer-funded cash-out at the default. The detached watcher saved the final record and logs in `choice_model/output/phase1-gates-20261209-063322/`. The runner now includes the four supplemental checks. [Gate runner](../choice_model/ops/run_gates.sh)

The Phase 1 provider-price check needs to reconcile the memo's examples with the formula. Applying its inpatient, outpatient, and professional ratios with the code's existing drug and other-service terms gives 0.7987 for 125/110 and 0.7134 for 100/100. The memo gives 0.8022 and 0.7169. The published paper reports the service-specific commercial-to-Medicare ratios. [Hanson et al., exhibits 2–4](https://www.healthaffairs.org/doi/full/10.1377/hlthaff.2024.00913)

## Audit and deferred public-option batch

Direct inspection of choice\_model/R/, base\_file/R/, and run\_projection.R identifies eight material defects—four concrete code or reporting bugs and four structural, data, or accounting defects—including several not recorded in the existing known-issues list. Note that routine audit checks on 14\_ptc\_full.R and 18\_ledger.R’s sign algebra passed: 14\_ptc\_full.R properly multiplies factor-1 gross1\_elig by public tier factors ev$fpowhenru{n}_{p}rojection.Rpassessolvede$factors3, and ledger\_compute()’s sign on revenue\_gain\_B \= \-(es$ta{x}_{B}-eb$tax\_B) is algebraically sound because tax\_B measures foregone tax exclusion12. The genuine errors lie elsewhere:

| Severity | File & Function | Verified Defect in Source Code | Quantitative Impact & Consequence | Category |
| :---- | :---- | :---- | :---- | :---- |
| **Critical** | 28\_public\_option.R (po\_f\_eval) | **Family po\_delta Applied Per HIU Instead of Per Member:** Ruling 11 specifies po\_delta in \$/yr per covered person13, yet po\_f\_eval() passes scalar po$deltadirectlytop{o}_{c}ompose()withoutmultiplyingbythecolumn’scoverednongroupmembercount(F$tc$N$MKT \+ F$tc$N\$OFF)13. | Understates family preference sensitivity (delta \= \-600 or \+300) by 2× to 4× for multi-person families across all upcoming sensitivity runs. | **Code Bug** (Violates Ruling 11\) |
| **Critical** | 18\_ledger.R (ledger\_esi\_state) vs. 04/08 utility | **Voluntary-ESI Cash-Out Asymmetry:** ledger\_esi\_state() assumes 100% taxable wage pass-through for workers who *voluntarily decline a still-offered ESI plan*, even though household utility gives those workers \$0 in cash compensation12. | Books **\-\$7.7B/yr in phantom tax revenue** in the 2026 Public Option smoke (2.44M voluntary ESI leavers forfeiting \~\$18.5k in employer contributions)13 and overstates exclusion offsets in perm\_offers, grid, MediKids, and Buy-In scores. | Structural / Accounting Defect |
| **High** | 28\_public\_option.R (po\_pi\_rate) vs. 26\_medicare\_buyin.R | **Conflicting and Unsourced Provider Price Ratios:** 28\_public\_option.R uses an explicitly unsourced private blended rate b \= 1.5 (1.68 hospital, 1.25 physician)13, whereas 26\_medicare\_buyin.R hardcodes 2.282 hospital and 1.466 physician12. Peer-reviewed 2021 CMS EDGE claims (Hanson et al. 2024, *Health Affairs*) establish **1.52× blended Marketplace** (1.60 inpatient, 2.27 outpatient → 1.91 blended hospital; 1.22 professional) and **1.79× small-group ESI**14. | Replacing unsourced 1.68/1.25 with Hanson et al.’s 1.91/1.22 shifts pi\_rate for 125/110 from **0.8237 to 0.8022** (-2.2 pp deeper public discount)15; meanwhile 26\_medicare\_buyin.R overstates ACA hospital prices by \~19%, inflating Buy-In savings. | Data / Consistency Defect |
| **High** | 11\_employer\_offers.R (eo\_levels, eo\_drop\_probs) | **Over-Sorted Wage Cells and Flat Scalar kappa:** Default d72 (offer\_mix \= "own\_cell") groups low-wage workers into 100%-low-wage firms and high-wage workers into 100%-high-wage firms, applying one kappa identically to \<25-worker and 1,000+-worker firms12. Empirically, small-firm offer elasticity is **\-0.50 to \-1.16** while large-firm (1,000+) elasticity is **\~0**16. | Primary structural candidate behind the **400%+ FPL entrant shortfall (-1.27M)** and **1.56× credit/entrant overshoot**: without mixed-wage small firms, higher-income coworkers at small employers rarely lose ESI and enter with modest credits2. | Structural Defect |
| **High** | 04\_utility.R, 08\_family\_utility.R, 11\_employer\_offers.R | **2019 Linear CARA Default and Employer Halt Under 2021 Log Utility:** Constant dollar beta produces the exact same choice-index shift at \$30k and \$120k income, and un\_cap \= Inf leaves uninsured tail risk uncapped1. Meanwhile 11\_employer\_offers.R halts under utility\_form \= "2021" because WTP divides by scalar beta12. | Leaves low-income adults too inelastic relative to Finkelstein–Hendren–Shepard (8.3e-4 vs. \~2.3e-3)2 while making unsubsidized higher-income buyers too price-sensitive, distorting Public Option and ePTC income gradients. | Structural Defect |
| **Medium** | 13\_projection.R (proj\_align, lines 173–182) | **Family Alignment Dropped on Delta Rebuild:** Updates S$cal$delta and F$cal$shift, but never updates F$cal$delta12. | Silently drops family alignment whenever downstream code rebuilds shifters from delta (offer\_two\_way, p4 projections, build\_scenario\_state() modifiers)12. | **Code Bug** (Known Latent) |
| **Medium** | 28\_public\_option.R (po\_ledger, po\_diagnostics) & run\_projection.R (line 170\) | **HIU-vs-Person Mislabeling and Wrong Benchmark Weighting:** po\_ledger()\$public\_persons\_m counts multi-person HIUs once instead of summing members (noted in a test comment and bypassed in po\_score\_tables.R, yet written directly as po\_public\_persons\_m by run\_projection.R line 170\)12. po\_diagnostics() computes its "enrollee-weighted" effective benchmark via weighted.mean(ratS, sw)—weighting by *all* singles and ignoring families and marketplace shares13. | Understates raw CSV po\_public\_persons\_m by \~30–40%; biases reported effective benchmark reductions toward populous states regardless of actual exchange enrollment. | **Code Bugs** (Reporting) |
| **Medium** | base\_file/R/10\_reweight.R & 00\_params.R | **Population Scope Inflation (+3%) and Circular Spending Undo:** Reweights CPS to CBO’s **283.4M** Social Security area population (including institutionalized and overseas populations) rather than HISIM2’s **\~275M** civilian noninstitutionalized scope (stage2\_ss\_area \= FALSE already exists in build\_v5.R)2. spend\_scale \= 1/1.1253 then undoes Step 08’s \$6,700 NHEA calibration12. | Inflates modeled coverage and budget counts by \~3% across all policies and leaves an unverified spending-level divergence from HISIM2. | Scope / Calibration Defect |

#### **Why the Unregistered 2028 Public Option Smoke Saved Far More Than Expected**

In PROJECT\_STATE.md, the unregistered 2028 H1 current-law public option smoke run saved **\-\$14.5B (convention)** and **\-\$6.3B (bound)**, well beyond your registered CY2028 no-offer expectations of **\-$3B(range-$12B to \+\$6B)** convention and **\+$5B(range-$5B to \+\$14B)** bound5. Four interacting model mechanisms account for that \~\$11B bound swing without requiring an arithmetic bug in 14\_ptc\_full.R:

> 1. **The Shrunken, Sicker 2028 Aligned Pool Magnifies Risk-Pool Compression:** Your expectations extrapolated from 2026 static runs on the *enhanced* pairing (a large, healthier \~21.8M pool). In 2028 under current law, run\_projection.R’s alignment shrinks the base marketplace from 15.16M down to **10.81M**, driving Base R from 1.035 to **1.117**2. Just as permanent enhanced PTCs cut benchmark premiums by \-8.3% in 2028 versus \-5.1% statically in 2026 (+3.2 pp deeper), introducing a \~17%-cheaper public plan in 2028 pulls 2.5M–4.0M healthier uninsured and ESI leavers into that small, adverse base pool, compressing private phi\_std far more deeply than in 20262. At the model’s documented sensitivity (\~1.6% gross PTC reduction per 1% benchmark drop)2, an additional 4–5 percentage points of risk-pool compression generates roughly \-$6Bto-$8B in extra PTC savings.  
> 2. **Base-File 98% CSR Concentration Lets L\_po Undercut Private L:** Because \~98% of base-file silver enrollees receive CSRs (po\_diagnostics.R), private silver carries a heavy CSR load (L0 \~28–30%)13. When unsubsidized (\>400% FPL) and non-CSR (250–400% FPL) consumers disproportionately shift into the cheaper public silver plan, the public silver CSR load L\_po drops below private L, widening the public-to-private silver price gap (fpo\_S / fv\_S \< q) and increasing federal savings through the credit cap (pmin(ptc, gross\_po))13.  
> 3. **Over-Elastic Choice Amplification (lambda \= 0.25, Representative Silver, Zero Inertia):** Pricing representative private silver at S\_2 overstates the public discount by \~2% of the silver premium13, while lambda \= 0.25 makes the public plan a near-perfect substitute (capturing 50–70% market share immediately with zero switching inertia). That drives an expected **\+2.5M to \+4.0M newly insured** under current law—an order of magnitude larger than Urban HIPSM’s \+155k–230k and 2×–3× larger than RAND COMPARE’s 0–1.2M on-exchange upper bound13.  
> 4. **Offers-Arm Current-Law Amplification (If Run on po\_offers):** Because "Bound net" retains *employer offer drops* while stripping out voluntary ESI declines13, any smoke comparison run on the offers arm under current law books full federal income and payroll tax exclusion revenue whenever \>400% FPL workers lose an employer offer, while paying **\$0 in PTCs** due to the restored 400% FPL cliff12. Even on the no-offer arm (po), mechanisms 1 through 3 alone explain a large negative bound surprise.

**Recommendation on the deferred 8-hour Public Option batch:** Do **not** run run\_po\_score.sh on v0.1.10. Executing that batch now would lock in results distorted by the per-HIU po\_delta bug, unsourced 1.68 hospital rates, the voluntary-ESI ledger asymmetry, and the 2028 aligned-pool artifact. Fix these first on v0.2-rebaseline.

**Instructions to Coding AI Agent:** Execute this overhaul on a fresh branch cut from main. Tag current main as archive/v0.1.10-d72 before modifying any file. Do not maintain bit-identity with d72 on v0.2-rebaseline; instead, enforce conservation identities, solver convergence tolerances, unit tests, and the automated Three-Tier Validation Harness. Run every R script single-threaded under UTF-8:  
OMP\_NUM\_THREADS=1 VECLIB\_MAXIMUM\_THREADS=1 LANG=en\_US.UTF-8 LC\_ALL=en\_US.UTF-8 Rscript ...

## **0\. Branch Setup and Governance Modernization**

Create the frozen archive tag and working branch before editing model files:

Bash  
git checkout main  
git tag \-a archive/v0.1.10-d72 \-m "Frozen snapshot of v0.1.10 (d72) prior to v0.2 structural rebaseline"  
git checkout \-b v0.2-rebaseline

Move legacy golden fixtures (choice\_model/tests/fixtures/defaults\_legacy.rds, defaults\_new.rds, defaults\_d72.rds and choice\_model/tests/reference/) into archive/v0.1.10\_fixtures/. Fix the locale serialization bug in choice\_model/tests/check\_defaults\_identity.R by normalizing the format-3 encoding field inside mat\_md5() to UTF-8 (and exporting LANG=en\_US.UTF-8 LC\_ALL=en\_US.UTF-8 in choice\_model/ops/run\_gates.sh) per ident\_d72\_locale\_diagnosis.md5. Update choice\_model/ops/run\_gates.sh so routine gates run all unit, conservation, and accounting tests plus choice\_model/validation\_v2/run\_all.R. Finally, create ops/build\_manifest.R emitting manifest\_v0.2.json (modeled on PolicyEngine’s certification boundary34) recording the git SHA, R version, PolicyEngine-US package version, and SHA-256 hashes of every processed base file and lookup CSV in choice\_model/data/.

## **1\. Workstream A (Priority P0): Bug Fixes and Accounting Integrity**

Complete all four P0 repairs and verify their new unit tests before touching behavioral equations.

### **A1. Fix Family-Delta Alignment in proj\_align() (choice\_model/R/13\_projection.R)**

In proj\_align() (lines 173–182)12, update F$cal$delta\[\[g\]\] alongside F$cal$shift so any downstream delta-based shifter rebuild (offer\_two\_way, build\_scenario\_state() modifiers, or MediKids family alternatives) retains year-specific alignment constants:

R  
proj\_align \<- function(S, F, c) {  
  S$cal<-S$cal0  
  F\$cal \<- F\$cal0  
  for (g in names(c)) {  
    if (c\[\[g\]\] \== 0) next  
    S$cal$delta\[\[g\]\] \<- S$cal0$delta\[\[g\]\] \+ c\[\[g\]\]  
    if (\!is.null(F$cal0$delta\[\[g\]\])) {  
      F$cal$delta\[\[g\]\] \<- F$cal0$delta\[\[g\]\] \+ c\[\[g\]\]  
    }  
    F$cal$shift \<- F$cal$shift \+ c\[\[g\]\] \* F$tc$N\[\[g\]\]  
  }  
  list(S \= S, F \= F)  
}

Add choice\_model/tests/test\_proj\_align\_delta.R verifying that rebuilding F$cal$shift via fm\_apply\_shifters() after proj\_align() matches F$cal$shift to 1e-12, and remove the offer\_two\_way refusal in aligned mode once passing.

### **A2. Fix 28\_public\_option.R Bugs and Unify Provider Payment Ratios (26 and 28\)**

Apply three targeted code fixes in choice\_model/R/28\_public\_option.R and replace conflicting hardcoded provider price ratios across Modules 26 and 28:

> 1. **Scale family po\_delta per covered member in po\_f\_eval():** Replace scalar po$deltainsidetheP{O}_{F}NGcompositeloopwithper-columnnongroupmemberscaling(n{g}_{N}<-F$tc$N$MKT \+ F$tc$N$OFF,passingdelt{a}_{a}<-po$delta \* ng\_N\[, a\] into po\_compose()). Confirm inside po\_compose() that vector delta is indexed cleanly (delta\[only\_q\] on the only-public branch) so Ruling 11 (\$/yr per covered person) holds identically for singles and families13.  
> 2. **Count persons—not HIUs—in po\_ledger()\$public\_persons\_m:** Replace sum(fw \* rowSums(x$fwpub))withsum(x$fwpub \* (F$tc$W$MKT+F$tc$W$OFF)) so both po\_ledger() and run\_projection.R (line 170\) emit true person counts matching po\_report()12.  
> 3. **Weight effective benchmarks by marketplace enrollees in po\_diagnostics():** Replace weighted.mean(ratS, sw) (which weights by all singles and excludes families) with marketplace-enrollee weights across both singles (sw \* rowSums(e1$sP[,mk,drop=FALSE]))andfamilies(rowSums(e1$fP \* F$tc$W\$MKT) using ratF), applying the same fix to po\_sensitivity.R and po\_decomp.R13.  
> 4. **Create unified choice\_model/data/provider\_price\_ratios.csv:** Replace the unsourced b \= 1.5 (1.68/1.25) ratios in 28\_public\_option.R and the 2.282/1.466 ratios applied to ACA switchers in 26\_medicare\_buyin.R with one empirically sourced table:

| Market Segment | Inpatient Hospital | Outpatient Hospital | Blended Hospital | Physician / Prof. | Rx Drugs | Primary Source |
| :---- | :---- | :---- | :---- | :---- | :---- | :---- |
| **Marketplace Nongroup** | 1.60 | 2.27 | 1.91 | 1.22 | 1.00 | Hanson et al. (2024, *Health Affairs*, 2021 CMS EDGE; 23:20 IP:OP weights)14 |
| **Off-Marketplace Nongroup** | 1.66 | 2.53 | 2.06 | 1.27 | 1.00 | Hanson et al. (2024, 2021 CMS EDGE)14 |
| **Small-Group ESI** | 1.85 | 3.07 | 2.42 | 1.31 | 1.00 | Hanson et al. (2024, 2021 CMS EDGE; 1.79 blended)14 |
| **Large-Group / All Commercial ESI** | 1.82 | 2.40 | 2.23 | 1.29 | 1.00 | CBO Pub. 57422 (2022); sensitivity 2.54 hospital per RAND Round 572 |

Update po\_pi\_rate() to split PROMPT’s 0.45 hospital share into 0.241 inpatient and 0.209 outpatient (matching the EDGE 23:20 hospital split), which yields sourced Marketplace pi\_rate values of 0.8022 for 125/110 and 0.7169 for 100/10015. Update 26\_medicare\_buyin.R so ACA Marketplace switchers are repriced off Marketplace EDGE ratios while ESI switchers are repriced off commercial ESI ratios.

### **A3. Repair Voluntary-ESI Ledger Pass-Through and Missing Budget Lines (choice\_model/R/18\_ledger.R)**

Add esi\_decline\_passthrough \= 0.0 (with sensitivity values 0.5 and 1.0) to cm\_params(). Inside ledger\_compute() and ledger\_path\_lines(), evaluate e\_nd (scenario probabilities at scenario premiums with offer drops zeroed out, dv \= NULL), compute tax\_decline\_gain \= \-(esi\_tax(e\_nd) \- esi\_tax(base)) separately from tax\_drop\_gain \= \-(esi\_tax(e) \- esi\_tax(e\_nd)), and book esi$revenu{e}_{g}ai{n}_{B}=ta{x}_{d}ro{p}_{g}ain+prm$esi\_decline\_passthrough \* tax\_decline\_gain while reporting both sub-components transparently.  
In the same module, implement three additional accounting upgrades: (1) add ledger\_bhp\_1332() covering Basic Health Program states (NY, MN, OR, and DC as of 20268) at statutory 95% of forgone PTCs scaled by benchmark changes, plus Section 1332 reinsurance pass-through states (accounting for \~5% of CBO 60437’s PTC deficit2); (2) set default ledger\_dual\_cost\_share \= 0.25 (sensitivity range 0.15–0.35) so dual-covered ECD1/ECD2 children are neither costed at \$0 nor over-counted at 100% upon reclassification (an artifact that explained \~83% of s14’s family Medicaid gain2); and (3) add choice\_model/data/state\_fmap\_2026.csv so state-targeted Medicaid reforms use state-specific FMAPs instead of a flat 60% national average12.

### **A4. Clean Base-File Population Scope and Spending Calibration (base\_file/R/10\_reweight.R, 00\_params.R)**

Build asec2026\_persons\_v6.rds with stage2\_ss\_area \= FALSE and dual\_draw \= "hiu" (already implemented in build\_v5.R12), aligning behavioral weights to CBO’s civilian noninstitutionalized under-65 population (\~275M, matching HISIM2) while storing the \~8.4M institutionalized/overseas SS-area residual in a metadata bridge table2. Remove the circular level\_target\_2015 \= 6700 multiplier (1.1253) in Step 08 and set spend\_scale \= 1.0 in 00\_params.R12, verifying spending levels directly against NHEA personal health care and 2024 CMS MLR benchmarks across insured, Medicaid, and uninsured groups.
