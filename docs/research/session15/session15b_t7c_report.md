# Session 15b, task t7c: decomposing the family-glitch miss (CBO 58313 Table 4)

Agent t7c. Analysis only. No defaults changed, no shared code edited, no git operations, PROGRESS_PLAN.md / timeline.md / README.md untouched. All numbers are the replica at session 14 defaults (base v4, beta 1.05e-3, theta 0.030, kappa 2.45e-4), glitch mode 1 (reporters keep the credit), static (phi = 1), families only, unless stated. Singles are identical under the two rules, so the family-only static run is the same experiment as t3's "Mode 1, static" row; it reproduces it (outlay change 9.28 B vs t3 9.3 B).

## 1. What I did and why

* **Read CBO 58313** (`references/cost_estimates/2022-07_58313_...Crapo_letter.pdf`, text extracted with `pdftotext`; no R). What the letter gives on this policy (it is a short section plus Table 4; the underlying report is CBO 57962, not in the repo):
  * May 2022 baseline, proposed rule (87 FR 20354). Averages over 2023-2032: nongroup +0.9M, employer -0.6M, uninsured -0.4M, Medicaid/CHIP +0.1M.
  * Outlays (direct spending) FY2023-2032 $43.7B, "primarily driven by an increase in premium tax credits for people newly receiving them"; revenues +$10.1B "from people no longer receiving the tax exclusion"; deficit +$33.6B. The letter gives nothing on the number of people affected, their income, age, family type or prior coverage, and nothing on affected family members vs workers. So the comparison below is on totals only.
  * Table 4 outlays by FY ($M): 1,622; 2,236; 4,259; 4,595; 4,679; 4,879; 5,327; 5,608; 5,225; 5,278 (FY2023-32). Phase-in is visible in FY2023-25.
  * Subsidy regime in CBO's world: Table 1 shows the original ACA schedule from 2023 (ARPA enhancement expires after 2022 in the May 2022 baseline, the letter is before the IRA). That matches the replica's 2026 post-expiration world.
* **CBO's implied cost per new nongroup enrollee** (nominal, and the letter reports only the 10-year average 0.9M, so these are approximate): FY2023-32 $4.37B/yr avg / 0.9M = about $4.9k; FY2026-32 average $5.08B / 0.9M = about $5.6k; FY2026 $4.6B / 0.9M = about $5.1k. Revenue offset $1.0B/yr, about $1.7k per person leaving employer coverage (0.6M).
* **Correction to t3's comparator.** t3 compared the model's $10.3B to "about $4.0-4.6B". $4.0B is the 11-FY average including phase-in years with zero or half enrollment. The steady-state comparator is FY2026-32, $5.08B average (FY2026 $4.6B). The cost miss is therefore **2.0x (2.2x on FY2026)**, not 2.5x.
* **Decomposition run** (`t7c_glitch_decomp.R`): glitch-calibrated families (mode 1) vs the same shifters under the fix rule, plus the reverse direction (glitch re-imposed on fix-calibrated families). Saved member-level (expected coverage-type probabilities per member under each rule) and HIU-level tables (`s15_t7c_decomp_{fwd,rev}.rds`), summarized by `t7c_glitch_report.R`, `t7c_glitch_extra.R`, `t7c_glitch_obs.R` (these read the RDS, seconds).
* **Counterfactual** (`t7c_glitch_cf2.R`): add ESI and MCD intercepts for "exposed" HIUs so that predicted ESI and MCD person counts among exposed HIUs equal the observed counts in the glitch baseline; keep them in the fix scenario.

## 2. Results

### 2a. Who the 3.08M newly credit-eligible people are (fwd, mode 1)

All numbers are persons, millions. "Newly eligible" = credit-eligible under the fix, not under the glitch rule, and (mode 1) not a reporter of subsidized coverage. They live in HIUs holding 7.44M modeled persons (4.4M of whom are not themselves newly eligible, see 2c).

| Cut | Newly eligible (M) |
|---|---|
| **Role** | children 1.16; other adults (spouse etc.) 1.92; workers (offer holders) 0.00 (barred under both rules) |
| **Age** | 0-5: 0.38; 6-18: 0.78; 19-25: 0.08; 26-44: 0.84; 45-64: 1.01 |
| **HIU income (projected FPL%)** | <100: 0.01; 100-138: 0.11; 138-200: 0.79; 200-250: 1.03; 250-300: 0.60; 300-400: 0.52 (59% at 138-250) |
| **HIU type** | couple+kids 1.09; couple, no kids 1.02; single parent 0.98 |
| **Prior coverage (observed adjusted CPS)** | employer 2.56 (adults 1.51, children 1.05); uninsured 0.51 (adults 0.41, children 0.10); outside marketplace 0.01; Medicaid 0 (pub-flagged people are never on-plan, so cannot be newly eligible) |
| **Has a Medicaid/CHIP-eligible (pub) member in the HIU** | 44% of the newly-eligible HIUs |

Credit: **$3.0k per newly eligible person per year** (9.28B / 3.08M, all of them, take-up or not). Per marketplace gainer (+1.19M) $7.8k; per net nongroup gainer (+1.14M) **$8.1k** (t3's full run, with the premium loop and offers: 10.3 / 1.12 = $9.2k). Windfall to people already in a credit alternative is only $0.2B; $9.1B is credit to people who change alternative.

Outlay by HIU income band ($B / net nongroup gain M = $ per net new nongroup person): 100-138: 0.65 / 0.055 = 11.8k; 138-200: 3.55 / 0.48 = 7.4k; 200-250: 2.77 / 0.36 = 7.7k; 250-300: 1.37 / 0.14 = 9.5k; 300-400: 0.93 / 0.10 = 9.1k. 138-250 FPL carries 68% of the outlay. HIUs with children carry $3.3B, without $6.0B. Credit is close to the whole benchmark for these families (contribution at 138-250 FPL is 3-8% of income), consistent with the age-21 benchmark averaging $6.3k/yr in the exposed HIUs; I found no arithmetic bug in the credit.

### 2b. Model vs CBO, with the decomposition of each miss

| | Uninsured | Nongroup | Employer | Medicaid/CHIP | Outlay $B/yr |
|---|---|---|---|---|---|
| CBO 58313 | -0.4 | +0.9 | -0.6 | +0.1 | 5.1 (FY26-32 avg; 4.6 in FY26); deficit 3.4 |
| fwd, static, families only (this task) | -0.865 | +1.142 (mkt +1.186, outside -0.044) | -0.748 | +0.471 | 9.28 |
| t3 mode 1 with premium loop and offers | -0.84 | +1.12 | -0.77 | +0.48 | 10.3 |
| rev (glitch imposed on fix-calibrated base, sign flipped), static | -0.720 | +0.917 | -0.553 | +0.356 | 7.77 |
| **cf2: exposed-segment ESI and MCD intercepts, static** | **-0.325** | **+0.911** | -0.997 | +0.410 | **7.28** |

**Persons, base predicted vs observed, newly-eligible segment (the key finding).**

| Type | Observed | fwd base predicted | fwd scenario predicted | cf2 base | cf2 scenario |
|---|---|---|---|---|---|
| Employer | 2.56 | 1.12 | 0.69 | 2.22 | 1.62 |
| Marketplace + outside | 0.01 | 0.37 | 1.53 | 0.19 | 1.10 |
| Uninsured | 0.51 | 1.60 | 0.87 | 0.67 | 0.36 |

The model's glitch baseline puts 1.60M of these 3.08M people uninsured against 0.51M observed (and employer 1.12M against 2.56M). The shifters are calibrated by cell (head age band x income band, pooled over HIUs with and without offers), so the segment whose family premium is highest relative to income (7,260 vs a 9.96% cut-off, the very segment the fix affects) gets a low employer utility and a large predicted uninsured pool. The fix then moves 0.73M of this pool (46%) to the marketplace.

**(ii) Uninsured -0.84M vs -0.4M.**
* Established (measured): 76% of the uninsured decline is among members observed with employer coverage (-0.66M of -0.87M), 23% among members observed uninsured (-0.20M). Previously employer-covered children are only 0.10M of the decline (11%); all children 0.12M (14%); other adults -0.62M; workers (offer holders, not themselves newly eligible) -0.12M, who take self-only employer coverage while the family goes to the marketplace (alternative SM1). By HIU income: 138-250 FPL carries 73%.
* Established (counterfactual): recalibrating the segment (cf2, ESI and MCD intercepts for exposed HIUs, both on and off the policy) cuts the uninsured response to -0.33M (CBO -0.4) and nongroup to +0.91M (CBO +0.9), and outlays 22% (9.28 to 7.28).
* Conjecture: why the base misfit exists. The imputed family employee contribution is one number (7,260) for everyone; the realized contribution among low-income workers is probably lower and varies (so some exposed families are not truly exposed, and observed take-up of employer coverage is high). I did not test this.

**(iii) Medicaid/CHIP +0.47M vs +0.1M.**
* Established: 100% of it is from pub-flagged members (Medicaid/CHIP-eligible per PolicyEngine rules), 1.56M of them in the 7.44M-person newly-affected HIUs; no newly-eligible person can gain Medicaid. ESI falls 0.46M among pub members and MCD rises 0.47M: mechanically, in the model a pub child is "F" (employer) under every employer family alternative and "M" (Medicaid) under every marketplace or SMk alternative (R/08 `fm_member_cover`), so each family that leaves the employer family plan moves its pub kids ESI to MCD with probability 1. Children 0-18 account for all of it (0-5: +0.15; 6-18: +0.32). 85% of it is in the 138-200 FPL band (+0.40M): parents above Medicaid income limits with children eligible for Medicaid/CHIP. Pub members observed on Medicaid in those HIUs (0.82M) go +0.25M, observed ESI (0.61M) +0.17M, observed uninsured (0.13M) +0.05M.
* Established: the Medicaid gain is ESI exit times the pub-kid share. Medicaid/ESI-decline is 0.47/0.75 = 0.63 in fwd and 0.41/1.00 = 0.41 in cf2, vs CBO 0.1/0.6 = 0.17.
* Established: it is almost entirely families. t3's +0.48M total vs +0.471M for families, so singles add about 0.01M. `HISIM_MCD_BAR` (M4) gates singles' and the employer-offer module's credit eligibility (R/03, R/11); families already exclude pub members from marketplace plans (R/07, `on_plan = lawful & !pub`) and the glitch switch touches only families. So **MCD_BAR=0 cannot change this number; I deduced this from the code and did not run it.**
* Established: the base fuzz is not the main cause. Putting an MCD intercept on exposed HIUs so base MCD equals observed (0.823M) changes +0.47 to +0.41.
* Conjecture: CBO's +0.1M reflects fewer Medicaid-eligible children in the families that leave employer plans, or kids staying on Medicaid in the baseline (not leaving "employer" status in CBO's accounting). The letter does not say.

**(i) Cost 2.0x CBO (10.3 vs 5.08; 2.2x vs FY2026's 4.6).** Cost = enrollment x credit per net enrollee.
* Enrollment: 1.12 / 0.9 = **1.24x**. Per net nongroup enrollee: 9.2k vs CBO about 5.6k = **1.64x** (2.0x on the table above; product 2.03). In cf2 (static) enrollment is 1.01x and per head 1.43x ($8.0k): so the segment misfit explains the enrollment excess and about a fifth of the cost excess; it does not explain the per-head credit.
* Price vintage (conjecture; numbers from my memory of KFF's average benchmark for a 40-year-old, about $452/month in 2022 and about $625 in 2026, ratio 1.38, **not verified in this task, not in the repo**). Relative to CBO's own projection of 2026 premiums (about +3-4%/yr from 2022, my assumption) the factor is about 1.2. A factor 1.2 to 1.38 on the credit brings cf2 per head from 1.43x to about 1.04-1.2x. If CBO's per-head $5.1k (FY2026) is the right comparator, the vintage story closes most of the per-head gap once the segment is recalibrated, but not before.
* Composition: the model's new enrollees are concentrated at 138-250 FPL where the credit is nearly the whole benchmark ($7-8k per person); CBO's table gives no mix. Conjecture only.
* Revenue offset (not modeled): about -0.75M employer at CBO's implied $1.7k each is about $1.3B/yr. The model's deficit effect is therefore about $9B/yr (t3: about $9B), against CBO's $3.4B.
* CBO's FY numbers include phase-in and timing (refundable credits partly paid in the following FY); the FY2026-32 comparator is a steady-state proxy.

### 2c. Effect of the fix already being current law ("fwd" vs "rev"), and an interpretation point for t3

* fwd (glitch-calibrated base, fix as policy) vs rev (fix-calibrated base, glitch imposed): the same 3.08M newly eligible, but the response is 19-35% larger in fwd (nongroup +1.14 vs +0.92, uninsured -0.87 vs -0.72, employer -0.75 vs -0.55, Medicaid +0.47 vs +0.36, outlay 9.28 vs 7.77). In both the base predicts 1.58-1.60M uninsured in the segment against 0.51M observed; the rev scenario (current law, calibrated to the observed 2026 enrollment) still predicts 1.27M of them on the marketplace against about 0.003M observed. So the over-prediction is present in the calibrated current-law world, not only in the glitch world: the cell calibration does not reproduce the segment.
* fwd policy-world family credits are $65.0B, rev policy-world (current law) $55.9B (glitch-calibrated base $55.75B, fix-calibrated base glitch-imposed $48.1B): the glitch-calibrated shifters, evaluated at the fix rule, overshoot the calibrated current-law credit total by $9B. That is the same segment effect seen in dollars.
* **Mode 1 is not CBO's pre-fix world.** Mode 1 keeps all CPS reporters of subsidized coverage credit-eligible under the glitch rule, and 2.58M persons in HIUs that the glitch rule bars (offer, self-only affordable, family unaffordable, >=100% FPL) are such reporters, of whom 1.66M are observed on a marketplace plan (`s15_t7c_obs_takeup.txt`; rough, on-plan members, includes some who would have been eligible anyway). Those are people the 2023 fix has already brought in, and mode 1 treats them as eligible in both worlds, so mode 1's +1.1M is the additional response of the non-takers on top of roughly 1.7M observed takers. CBO's 0.9M is the full effect in 2022. Mode 2 (reporters barred) is 3.3M and was rejected in t3. Because the realized 2026 take-up in the data (about 1.7M marketplace) already looks larger than CBO's 0.9M nongroup net (CBO's is net of people who switch from unsubsidized nongroup, and takes the family's coverage in net terms), the true full-effect comparison is not well identified by either mode. Treat mode 1 vs CBO as a response-of-non-takers test, not a full replication.

### 2d. Vintage caveat

CBO's letter is July 2022 against the May 2022 baseline (before the IRA). Implications: (1) 2022 premiums, about 28% lower than 2026 on the figures I recall (unverified); (2) a 2022 population and employer-offer and contribution distribution (the replica uses CPS 2026 and one imputed contribution, 1,530 / 7,260, for everyone); (3) the proposed rule, not the final (the final rule of April 2023 is the same self-only/family logic; I did not check detail); (4) the 10-year average includes phase-in, so 0.9M is an average, not the 2026 level; (5) enhanced credits expire after 2022 in that baseline, matching the replica's original ACA schedule, so the subsidy regime is comparable; (6) CBO's baseline marketplace was projected to shrink after 2022; the replica's 2026 base is the observed 2026 marketplace.

## 3. Ranked causes (what is established, what is conjecture), with cheapest tests

1. **Segment misfit in the base (established as a measurement; mechanism conjecture).** The cell-level calibration leaves the newly-eligible segment with 1.60M predicted uninsured (0.51M observed) and 1.12M employer (2.56M observed). Explains the uninsured miss (-0.84 vs -0.4: cf2 gives -0.33), the nongroup excess (+1.12 vs +0.9: cf2 +0.91) and about a fifth of the cost excess.
   * Cheapest fix 1: an "exposed under the fix" dimension in the ESI (and MCD) shifter cells, or the two-intercept version in `t7c_glitch_cf2.R` promoted behind a switch. My first attempt, a full cell dimension in `fm_member_cells`, did **not** converge in 22 minutes (the member-cell contraction is slow when one cell has very different offsets from the rest); the intercept version converged in 340 cheap iterations after the 2.5-minute setup. Under this fix employer rises to -1.0M (CBO -0.6) and Medicaid stays at +0.41, so fix 2 is still needed.
   * Cheapest fix 2: segment-heterogeneous employee contributions (income- or firm-size-dependent, e.g. MEPS-IC) so the exposed set and its employer utility are realistic; needs data, not cheap.
2. **Price vintage 2022 vs 2026 (conjecture, numbers unverified).** Factor 1.2-1.38 on credit per head. Cheapest test: rescale `base21` and the benchmark by 1/1.2 and 1/1.38 in both worlds, recalibrate, rerun cf2 (about 5 minutes per run). Arithmetic only, not run. Check the KFF/CMS numbers first.
3. **Credit per head concentrated at 138-250 FPL, close to the full benchmark (established descriptively; whether CBO's mix is different is unknown).** Cheapest test: none from the letter; CBO report 57962 may give income detail. If it does, compare the band shares in 2a.
4. **Medicaid mechanism (established): pub kids follow the family out of employer coverage with probability 1.** Cheapest fixes to test: (a) forbid EF/ECD (family plan with the kid on it) for HIUs with a pub kid unless observed, forcing EPO (kid on public) in base and scenario: Medicaid gain then goes toward 0 (not run; conjecture on size); (b) calibrate an MCD shifter by "has pub child x has offer" cell (cf2's MCD intercept is a version: 0.47 to 0.41 only).
5. **Revenue offset not modeled (established).** Deficit effect is about $9B vs $3.4B; adding about $1.3B/yr changes the comparison little. Cheapest: report outlays only, as t3 did, and say so.
6. **Mode 1 vs full effect (established as an interpretation issue, section 2c).** Not fixable by a switch without a decision about what counts as the glitch world; t3's decision stands, flagged.

## 4. Decisions and changes in empirical meaning

* Static, families-only evaluation as the unit of analysis (matches t3 mode 1 static: 9.28 vs 9.3 B). No empirical change.
* Outlay measure: same as t3's `ptc_total()` logic at phi = 1 (credit of each marketplace and SMk alternative, gross minus net price). Matches t3.
* cf2 changes empirical meaning: it adds two shifters conditioned on the fix-exposed segment and uses the observed segment counts as targets. It is a counterfactual, not a proposed default; reported only to size the effect.
* Steady-state CBO comparator FY2026-32 average (5.08B) replaces t3's 4.0-4.6B for cost ratios. This changes how the miss is described (2.0x, not 2.5x), not any model output.
* Not adopted, not tested: any change to `mcd_credit_bar`, the glitch switch, or contributions. Defaults unchanged.
* Unverified inputs flagged: 2022 and 2026 benchmark premiums (my memory), the CBO per-person arithmetic uses the 10-year average 0.9M.

## 5. Runs (command, wall time, avoidable?)

All `OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1`, project root, one R process at a time (other agents were running; load average about 4-5).

| # | Command | Start-end | Wall | Avoidable? |
|---|---|---|---|---|
| 1 | `Rscript choice_model/analysis/t7c_glitch_decomp.R` (2 `setup_families`, fwd and rev) | 00:11-00:20 | 9 min | No |
| 2 | `Rscript .../t7c_glitch_report.R fwd` / `rev`, `t7c_glitch_extra.R` x2, `t7c_glitch_obs.R`, one inline `Rscript -e` | 00:20-00:50 | seconds each | No |
| 3 | `Rscript .../t7c_glitch_cf.R` (full cell dimension), first run | 00:22:52 | seconds, died: zero-target cells | Yes (cell fallback logic) |
| 4 | same script, second version | 00:24:00-00:46:27, killed | 22.5 min | **Yes**: the calibration did not converge (no iteration cap on my side; `maxit` 20000). Dropped; `t7c_glitch_cf.R` stays in the repo as a non-working attempt |
| 5 | `Rscript .../t7c_glitch_cf2.R` first version (undamped, 60 iterations) | 00:46:29-00:48:55 | 2.5 min | Yes: oscillated |
| 6 | `t7c_glitch_cf2.R` damped (0.25), 400-iteration cap | about 00:50-00:53:05 | about 3 min | No |

Web: none (CBO PDF only). I did not check the KFF premium figures.

## 6. Files

New: `choice_model/analysis/t7c_glitch_decomp.R`, `t7c_glitch_report.R`, `t7c_glitch_extra.R`, `t7c_glitch_obs.R`, `t7c_glitch_cf2.R`, `t7c_glitch_cf.R` (non-converging attempt, kept for the record). Outputs in `choice_model/output/`: `s15_t7c_decomp_fwd.rds`, `s15_t7c_decomp_rev.rds` (member and HIU tables), `s15_t7c_report_fwd.txt`, `s15_t7c_report_rev.txt` (head of rev only, truncated by a pipe), `s15_t7c_extra_fwd.txt`, `s15_t7c_extra_rev.txt`, `s15_t7c_extra2.txt`, `s15_t7c_obs_takeup.txt`, `s15_t7c_cf2.csv`, `s15_t7c_cf2_seg.csv`, progress/log files `s15_t7c_*progress.txt`, `s15_t7c_*run.log`. Scratch text of the CBO letter: a `pdftotext` copy outside the repo.

Reproduce (about 9 + 3 minutes):
```
OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/t7c_glitch_decomp.R      # RDS tables
OMP_NUM_THREADS=1 Rscript choice_model/analysis/t7c_glitch_report.R fwd                            # seconds
OMP_NUM_THREADS=1 Rscript choice_model/analysis/t7c_glitch_extra.R                                 # edit the RDS name for rev
OMP_NUM_THREADS=1 Rscript choice_model/analysis/t7c_glitch_obs.R
OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/t7c_glitch_cf2.R          # segment recalibration counterfactual
```

## 7. Still open

* The per-head credit gap after recalibration (cf2 1.43x) rests on an unverified price-vintage factor; check KFF/CMS 2022 vs 2026 benchmark premiums and CBO 57962 for income and age detail of the affected people.
* Promote cf2 (or a proper exposed-segment cell) behind a switch and test it on the other two held-out scores (CBO 61734 indexing, 2.0x cost miss in t3) and on the Medicaid miss; check it does not worsen the base fit elsewhere.
* Medicaid: test fix (a) in section 3 (EF/ECD unavailable for pub-kid HIUs) and (b), neither run.
* Run cf2 with the premium loop and offers (static only here); price-vintage rescale run; final-rule vs proposed-rule detail.
* The identification of "glitch world" in mode 1 (section 2c) needs an owner decision before the 0.9M comparison is treated as a full-effect test.
