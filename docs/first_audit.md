# PROMPT methodology audit 1: a hostile referee's read

Date: 2026-12-13. Repository state: `main` at `e28fa33` (tag `v0.2.2`), plus the uncommitted MediKids change described at the end.

**Question.** Does the PROMPT code do what the README, `results/scorecard_v02/RESULTS.md` and `prompt_v02_report.html` say it does? Are the tests valid tests? Are any reported numbers hallucinated?

**Stance.** The reviewer assumed this is AI-generated code that does not work, then tried to prove it.

**Method.**
- Four independent read-only audits, each with file and line evidence:
  - calibration against the literature;
  - credit, premium, employer and ledger mechanics;
  - the public option, Medicare buy-in and MediKids modules;
  - tests and number provenance.
- My own reading of the choice engine.
- A brute-force numerical check of the choice probabilities.
- One run of the fast test suite and each orphan test (24 files in no runner).
- Re-derivation of the conservation and ledger checks from the tracked CSVs.
- The slow suite and the scorecard were **not** rerun.

A second reviewer should treat every claim below as checkable and try to overturn it.

---

## 1. Verdict

**PROMPT is a real model, and the engine does what the code says.** A skeptic who reads the code has to concede that. The problems sit in the layer on top: how calibration is described, which comparisons are called "hits", a few mislabeled or untraceable comparators, one undisclosed departure from a preregistration, and a test suite that never touches the policy scores.

**Is anything fatal?** Nothing is fatal to the model. Three items are serious enough that a referee would reject the report *as currently worded* until they are fixed:

1. **One comparator number does not match its source.** The family-glitch comparator in `historical_tests.csv` reads "CBO 58313 (+0.44M insured, +0.99M nongroup, −0.66M ESI)". The local CBO 58313 extract (`references/text_extracts/2022-07_58313_health_insurance_policies_Crapo_letter.txt`, lines 168-180) says +0.9M nongroup, −0.6M ESI, −0.4M uninsured and +0.1M Medicaid/CHIP, averaged over 2023-2032.
   - The digits 0.44, 0.99 and 0.66 appear nowhere in `references/`.
   - This is the one place the audit found a number that looks invented. Since the user asked about hallucination specifically, it belongs at the top.
   - The model's +0.33M insured is still close to CBO's +0.4M. Its +0.37M nongroup and −0.09M ESI are far from +0.9M and −0.6M, so it is not a hit on the parts that matter.
2. **The Medicare buy-in row departs from its preregistration without saying so.**
   - The preregistration (`docs/research/preregistrations/medicare_buyin_v02_score_decisions.md`, deleted in `01384a3`; see `git show 01384a3^:<path>`) fixed the graded design by an AV rule. Its December 12 addendum computed the AVs: `ffs_bare` 0.786, `ffs_medigap` 0.870, `ma_integrated` 0.808. The comparator is therefore `ma_integrated`, and the preregistration says "employer offers on."
   - `run_scorecard.R:338` runs the default `ffs_medigap` (`00_params.R:435`) with `offers = "none"`.
   - The 2.77M take-up and the +1.02M "narrow miss" therefore come from a design the preregistration said to report but not grade. A referee who finds one silent deviation will discount every other preregistered grade.
3. **The enhanced-credit "hit" is the net of two offsetting misses.** On the permanent extension, PROMPT's insured gain (+3.16M) lands near CBO's (+3.4M). Its parts do not:

   | | PROMPT | CBO |
   |---|---:|---:|
   | Insured | +3.16M | +3.4M |
   | Marketplace | +9.86M | +6.9M |
   | ESI | −7.34M | −3.5M |
   | Net federal cost | $50.0B | $35.0B (ten-year average) |

   - The README does list the ESI over-response as a miss. RESULTS still leads with the insured count as a hit and does not list cost as a miss.
   - A referee will say the headline match is partly an accident of offsetting errors in the employer and Marketplace responses. That is a fair reading.

Everything else is "taking liberties": calibration choices described more confidently than the evidence supports, plus checks presented as validation that hold by construction. Each is fixable with wording, a label, or one rerun.

**On calibration specifically:** the user's framing, "a little bit of liberty with how we've calibrated it off the literature," is right for β, but not quite for Tebaldi. β is a real search over literature targets, set at the edge of a band rather than at a best fit (section 3.1). The Tebaldi age gradient is a genuine miss: all five age bins fail at the paper's own standard errors. A referee will call that a failed literature test, not a liberty.

---

## 2. What the skeptic has to concede

Each item was verified directly, not taken from the docs.

- **The choice probabilities are correct.** I checked `nl_probs` (`02_nested_logit.R`) and `gnl_probs` (`06_gnl.R`) against brute-force textbook nested logit and Wen-Koppelman GNL formulas. The test used random utilities, fractional allocation weights and an unavailable alternative. The maximum absolute error was 1.1e-16 (NL) and 3.9e-16 (GNL), and rows sum to 1. Script: `/private/tmp/claude-501/s/367716391288/scratchpad/nl_check.R` (scratch, not in the repo).
- **The credit schedules match the law** (`00_params.R:684-698`, `01_plan_design.R:104-123`).
  - The 2026 original schedule is 2.10% below 133% FPL, then 3.14, 4.19, 6.60, 8.44, 9.96, 9.96 at 133/150/200/250/300/400, with no credit above 400%. This matches Rev. Proc. 2025-25.
  - The enhanced schedule is 0, 0, 2, 4, 6, 8.5 with no cliff. This matches ARPA/IRA.
  - The credit is max(0, benchmark − applicable % × MAGI), capped at the chosen premium.
  - CSR variants are 94/87/73 at 150/200/250% FPL.
  - Other rules: an ESI affordability firewall at 9.96%, a Medicaid credit bar, and a correct 2023 family-glitch fix (`07_family_data.R:160-186`).
- **The benchmark is real data:** CMS PY2026 second-lowest silver by rating area, age-rated on the federal 3:1 curve, applying the three-oldest-children rule.
- **The premium loop is a real fixed point** (`10_premium_loop.R:136-162`).
  - Premiums depend on enrolled-pool claims, and enrollment depends on premiums, solved by `uniroot`.
  - Silver-only CSR loading is implemented and feeds the benchmark, and therefore the credit.
- **The federal ledger sums independent components** (`18_ledger.R`): PTC split into outlay and revenue by tax liability, Medicaid at state FMAP, ESI exclusion at a constant-compensation rate, and BHP and 1332 lines.
- **The calibration really searches.**
  - β comes from `uniroot`/`optimize` in `validation_v2/15_v021_theta_fit.R`, and the committed logs reproduce 58.500831016448.
  - No CBO score is a target in the fit path.
  - The preregistration commit (`b84b2f8`, Dec 13 15:13) precedes the fit script (15:30) and the θ = 0 result (`f321329`, 16:38).
  - The BDS temporary-offer multiplier reproduces as 1 − exp(−(r + δ)T): 0.4115, 0.3709, 0.3376, 0.3092.
- **The policy modules are real code, not stubs.**
  - **Public option:** a within-tier log-sum of private and public variants, ratio pricing, and an outer premium root with an inner silver-load loop.
  - **Medicare buy-in:** a Medicare OOP engine with 2026 Part A/B/D cost sharing. The premium is solved actuarially ($12,570; pool net about 0).
  - **MediKids:** the accounting closes exactly. ESI-priority Medicaid +0.81M plus the dual change of +16.73M equals any-source +17.54M.
- **The code checks itself.** It calls `stop()` on identity failures (e.g. `calibrate_baseline` re-derives the shift matrix and halts on mismatch), rejects unknown or misspelled parameter names, and records exploratory passes in the preregistration memos.
- **The reported numbers trace to output files.**
  - Every headline number in README and RESULTS matches `policy_scores.csv`, `policy_scores_ledger.csv` and `eptc_temp_sensitivities_v021.csv`.
  - The v0.2.0 comparison numbers match `git show v0.2.0:` data.
  - One rounding slip: MBI take-up is printed as 2.77M, but the `d_mbi_m` column is 2.7636.

---

## 3. Where the skeptic wins

Ranked by how much damage each does in front of a referee. Items 1-3 of section 1 are not repeated here.

### 3.1 "Fitted strictly to published experiments" overstates the fit

The evidence is in `results/validation_v2/v021_refit/tier1_elasticities.csv` and `tier1_fit_status.log`.

- **β sits at a band edge, not a best fit.**
  - The band-passing interval for β is 50.78 to 58.50, and PROMPT uses its upper end, where the simulated CommCare response equals −27.0.
  - The −24 to −27 "band" is the range of the paper's point estimates across price thresholds ("24-27 percent at each discontinuity"), not a confidence interval. Finkelstein, Hendren and Shepard's own regression-discontinuity estimate is about −24 pp with an SE near 7 pp.
  - Unconstrained, the loss bottoms out near β ≈ 70.
  - The 12 significant digits on β are search-tolerance noise. `docs/v021_decisions.md` (V15) admits this; the README does not.
- **The Tebaldi pooled target is constructed.**
  - −5.684 is not a published number. It is the paper's age bins weighted by the model's own baseline enrollment (from an earlier run, `d28c70a`), with the 44-55 bins left out.
  - The ±1.0 pp band is an invented tolerance, not a standard error.
- **All five Tebaldi age bins miss at the paper's standard errors:**

  | Ages | Model | Target | Paper SE |
  |---|---:|---:|---:|
  | 26-31 | −5.82 | −7.43 | 0.20 |
  | 32-37 | −5.34 | −6.82 | 0.22 |
  | 38-43 | −5.58 | −6.55 | 0.22 |
  | 56-61 | −4.03 | −3.83 | 0.10 |
  | 62-64 | −3.83 | −3.14 | 0.08 |

  The model's age gradient is too flat. Young adults respond too little and older adults too much. That bears directly on any age-targeted policy, including the Medicare buy-in at 55+.
- **"Σz² = 0.54 < 3.84" is not a χ² test.** There are two moments and two parameters (β, θ), and the Tebaldi "z" divides by the invented 1 pp tolerance. Because of that tolerance, Tebaldi carries about 55 times CommCare's weight.
- **θ is unidentified.** θ = 0 is the preregistered fallback; θ = 0.25 fits better (0.07 vs 0.54) but pushes the base claims ratio to 1.25. RESULTS says this plainly.
- **The AFG offer slopes are exactly identified.** Three slopes are fit to three elasticities, so "inside the band" is by construction.
- **Two source papers are missing from the repo.**
  - Tebaldi and Abraham-Feldman-Graven are not in `references/`; `MANIFEST.md:34` lists Tebaldi as "still to get by hand". The Tebaldi bin values trace only to a commit note.
  - The BDS death rates behind the temporary-offer multiplier have no data file or pull script.
- **The scope of "no parameter is fit to a CBO score" needs a footnote wherever it appears.** It holds for behavioral parameters. The base file is still reweighted to CBO's Marketplace level (`level = "cbo"`) and Medicaid total (74.4M), and the outputs are then compared with CBO. The preregistration discloses this; the README headline does not.

### 3.2 "Hits" that are not independent tests

- **P.L. 119-21 (−5.27M vs CBO −6.0M).** RESULTS labels it "not held out," but it still sits under "Hits."
  - About 90% is mechanical. 10.2M adults are removed by a CPS hours screen (4.89M), procedural losses at a ratio of 1 (4.89M), and CBO's 10% churn. Calibrated take-up then turns that into −5.75M Medicaid. Behavioral re-absorption is about +0.48M.
  - The one out-of-sample check, the Arkansas 2018 backcast, removes 75.9% of targeted adults against about 25% observed.
- **Temporary credits insure more than permanent ones.** This follows directly from the 0.31-0.41 offer multiplier, so it is not evidence.
- **Family glitch.** See section 1, item 1.
- **Silver loading "+10.8% vs +11.4%".**
  - `render_report.R:711` labels the reference "REALITY (CMS filings)".
  - The code that produces it (`validation_v2/02_backcast_real_world.R:361`) calls it a "memo mechanical reference ±3 pp; not a behavioral grade."
  - It is a comparison with another calculation, not an observation.

### 3.3 Outside envelopes that cannot be traced to the repo

- **The public option "+0.3M to +1.8M" and the Medicare buy-in "+0.2M to +1.0M insured, 1.5M to 4.5M take-up" have no source document in `references/`.** `other_model_estimates.md` has no buy-in or public-option entry.
- **Related sources that do exist give different numbers.**
  - **Public option:** RAND RR3153 gives a 0.1M to 1.8M fall in *private individual-market enrollment*, not an insured gain.
  - **Buy-in:** Urban 103577 gives a +0.4M to +1.6M insured gain for a 50-64 buy-in, and RAND RR4246 gives 1.4M to 6.0M enrollment.
- **Against Urban's range, the buy-in "narrow miss" would be inside.** The envelopes look like the author's synthesis. They should either be sourced line by line or relabeled as synthesis.
- **Several benchmark values are derived, not printed.** CBO's $35.0B is $349.8B ÷ 10. The $27.6B is $82.9B ÷ 3. The −6.0M is 5.3M + 0.7M. The Urban −5.7% is arithmetic on "6 percent higher". All are reasonable, but each should say it is derived.
- **The H.R.1 row's −3.0M MKT and +0.6M ESI were not found** in the 2025-06-04 letter extract (brief search only).
- **The Sommers "~25%" Arkansas figure has no source file.**

### 3.4 Checks that hold by construction

- **"Coverage conservation, largest leftover 1.2e-12."** Each unit's probabilities sum to 1 in both states with unchanged weights, and `d_insured` is defined as `−d_un` (`run_scorecard.R:66`). This check catches only a dropped alternative or a weight misalignment.
- **"Ledger residual 0."** `net_B` is defined as the sum of the in-net lines (`18_ledger.R`, about line 602), so the check is an algebraic identity. I recomputed both from the CSVs (max 1.2e-12 and 6e-14), so the numbers are right, but they are not validation.
- **Nothing in the scorecard checks enrollment levels against the population universe,** which is what `CLAUDE.md` asks for.

### 3.5 Results driven by coding choices that the docs call behavior

- **MediKids ESI +1.44M.**
  - With `esi_ee1_tier = FALSE` (the default; L does not override it), employee contributions are two-tier. A family with two or more adults saves nothing on the employer premium by moving the children to MediKids. The kids keep an ESI shifter and get Medicaid-secondary OOP of about 0. Result: 16.7M dual-covered children.
  - A 3-tier employee+1 option (ratio 0.653, MEPS-IC) already exists in the code and is off.
  - RESULTS called this a "behavioral gap"; it now flags the contribution schedule (see section 6).
- **Public option private silver −18%.**
  - About −7 points come from ρ = 0.25, an assumed pass-through of public prices into private provider prices. About −12 points come from CSR-heavy enrollees sorting into the public plan, which collapses the private CSR load from 0.246 to 0.097.
  - Public prices depend on unsourced constants: 8% vs 17% admin loads, and 125%/110% of Medicare rates. Equalizing the admin loads moves the public/private price ratio from 0.757 to about 0.84.
  - The ESI −6.53M is compared to an envelope threshold defined for a different quantity (people leaving still-offered ESI).
  - The "60-iteration cap, largest gap 3.7e-5" in RESULTS describes a bracket endpoint, not the solution. The final root re-solves and converges. This is a minor overstatement *against* the model.
- **"4.79M policyholders' offers dropped"** counts eligible workers who did not take the offer and both earners in dual-earner households.
- **Two-person households pay the family-tier contribution.** This overstates unaffordable offers and credit eligibility for them.

### 3.6 Misses not in RESULTS' "Misses" list

- **Net federal cost** is not listed as a miss: $50.0B vs $35.0B, and $46.3B vs $27.6B for the temporary extension. CBO's year-one cost would sit below its ten-year average, so the real gap is larger.
- **The Tebaldi age gradient** (section 3.1).

---

## 4. Are the tests valid tests?

**Short answer.** The unit tests that run are real, and the fast suite passes. But no running test touches a policy score, and a third of the test files are stale or broken.

- **Fast suite:** 14/14 pass in 3 s. Most are real.
  - `test_core` checks hand-computed OOP, utility and uninsured-cost cases, and the nested logit against a translation of CBO's SAS formulas.
  - `test_log_cv_wtp` checks the vectorized CV solver against scalar `uniroot`.
  - Several tests check closed-form results, and one checks mass conservation on CMS data.
  - Weak ones: `test_params` pins values, `test_hom_key` is a cache-key regression, and `test_proj_align_delta` is near-tautological.
  - **No fast test calls `score_policy()`.**
- **Slow suite (10 files; not run in this audit).**
  - `check_v02_fixture` is a bit-identity fingerprint covering:
    - config and parameters;
    - the baseline calibration;
    - `eval_both` at two schedules;
    - the 2027 projection stock;
    - the Tier-1 moment vector.
  - **The fingerprint does not cover** offers, the ledger, the policy-level premium solve, P.L. 119-21, the buy-in, the public option or MediKids. It detects change, not correctness.
  - Some real-model checks run only under `LEDGER_FULL=1` or `GATE_SCOPE=full`, which the runner never sets.
  - Five tests `quit(status = 0)` with "SKIP" when the base file is missing, so missing data reads as a pass.
- **24 orphan tests run in neither suite.** They were left behind when `run_gates.sh` was deleted in `01384a3`.
  - **6 fail immediately** on removed presets (`s14`, `config/s14.R`): `test_tau_norm`, `test_medicare_buyin`, `test_mbi_member`, `test_offer_two_way`, `test_displaced_income`, `test_fam_cell_pool`.
  - **2 fail assertions:**
    - `test_esi_passthrough` expects near-quasilinear WTP; log utility gives a $5,080 WTP fall on a $5,435 cash gain.
    - `test_homogeneity` trips a guard because `utility_form = "2021"` is now the default.
  - **9 pass and 7 hit a 240 s cap with no failure.** `test_ecd_shifter` prints "CRITERION A.2 ... FAIL" as text and can never fail its exit code.
- **The policy numbers predate the current parameter code.** `policy_scores.csv` was produced at `e5591d6`, before v0.2.2 rewrote `00_params.R` (−295 lines). The fixture confirms the baseline, `eval_both` and Tier-1 moments are bit-identical, but no test or rerun confirms the policy scores on current code.
  - **The cheapest fix:** rerun `eptc_perm` on HEAD (about 15 minutes) and diff the row.

---

## 5. Stale documentation (all confirmed)

- **`README.md:3` and RESULTS' last section** say v0.2.1 is "on branch `v0.2.1-remove-cbo-fits` ... not yet merged or tagged." Tags v0.2.1 and v0.2.2 exist on `main`.
- **The renderer's log line says "6 tabs"** while the page has 7 (cosmetic).
- **`choice_model/README.md` is from the v0.1 era.** It refers to:
  - `preset = "d72"` (rejected now);
  - `s14.R`, `configA.R`, `rebaseline_phase1/2.R`, `run_gates.sh`, `validation/`, `analysis/` and `docs/archive/`, none of which exist;
  - design and rulings docs deleted in `01384a3`;
  - "32 test scripts" (there are 48);
  - a risk-adjustment switch `ra` that was removed.
- **`choice_model/run_projection.R:26-34`** defaults to `--preset=d72`, which `cm_params()` rejects, so a bare run errors.
- **RESULTS says Calibration A is archived at tag v0.2.0;** `render_report.R` and README still cite β = 25.01.
- **Headline prose is typed into `render_report.R` and `healthcare_model_slides.qmd`.** Tables read from the CSVs, but narrative numbers will not update on a rerun.

---

## 6. Changed in this session

Uncommitted at the time of writing.

- **The MediKids "stylized envelope" is no longer a comparator.**
  - The row is removed from `results/scorecard_v02/benchmarks.csv`.
  - In RESULTS, the table row now reads "No outside score; reported, not graded". The MediKids "hit" and "miss" bullets are removed, and a flag explains the ESI rise and the two-tier contribution schedule.
  - In `render_report.R`, a policy with no benchmark row now gets its name on the PROMPT row with "No outside score; not graded", and the narrative and code-map text no longer cite +19M or −15M.
- **PROMPT's MediKids estimate is kept** everywhere (+1.13M insured, +17.54M any-source Medicaid, $26.0B).
- **`prompt_v02_report.html` was re-rendered** and checked in the browser.

---

## 7. Recommended fixes, in order

1. **Correct the family-glitch comparator** to the CBO 58313 figures: +0.9M nongroup, −0.6M ESI, +0.4M insured, +0.1M Medicaid/CHIP. Regrade the row.
2. **Rerun the Medicare buy-in on `ma_integrated` with offers on** (the preregistered comparator), or label the current row as a departure from the preregistration.
3. **Rerun `eptc_perm` on HEAD** and diff it against `policy_scores.csv`.
4. **Fix the calibration wording in README and RESULTS.** Say β is "set at the CommCare band edge" and show the Tebaldi age-bin misses with the paper's SEs.
5. **Reframe the enhanced-credit result** as insured close to CBO, with Marketplace and ESI each off by about 2x in offsetting directions. Add net cost to the Misses list.
6. **Change the silver-loading label** from "REALITY (CMS filings)" to "mechanical reference."
7. **Move P.L. 119-21, temp > perm, and the AFG slopes out of "Hits"** into a "by construction or not held out" list.
8. **Source or relabel the public option and buy-in envelopes.** Add the Tebaldi, AFG and Hanson PDFs and the BDS inputs to `references/`.
9. **Replace the conservation and ledger-residual "checks"** with a check that enrollment levels sum to the universe.
10. **Fix or delete the 8 failing orphan tests, wire the rest into a runner,** and make missing-data cases fail rather than skip.
11. **Rewrite `choice_model/README.md`, fix the status lines and the renderer's tab count, and fix `run_projection.R`'s default preset.**
12. **Run MediKids with `esi_ee1_tier = TRUE`** as a sensitivity.

## 8. Questions for a second reviewer

- Is setting β at the CommCare band edge defensible, given that the unconstrained optimum is near 70? What would β ≈ 70 do to the enhanced-credit and P.L. 119-21 rows?
- Can a single scale parameter on log consumption match Tebaldi's age gradient at all? Or does the flat gradient show that the utility form, not β, is the constraint?
- Is the ESI over-response (κ fit to AFG offer elasticities) a calibration problem, or a mismatch between AFG's tax-price variation and a credit-driven outside option?
- Which of the section 3.3 envelopes can be sourced exactly?
