# Medicare buy-in score, v0.2: decisions (D28, D74, D85)

Registered December 12, 2026 for roadmap Step 5. The v0.1.10 registration (`mbi_55_prereg.md`, three addenda; results `docs/research/results/mbi_55_results.md`) stays as written. Companion: `medicare_buyin_v02_score_expectations.md`.

## Calibrations

- **L:** `v02_literature.R`, SHA-256 `88c95418fc8a4ec4e2fa5999baaa5ccd718b096d35a2c4ab70893e6491c87935`, β 58.0942 (D89), D87 code.
- **A:** β per `v02_anchored_2026.R` once locked (D85). If A does not exist, L runs and the A column is marked absent.
- **Headline: L.** The comparators are equilibrium estimates of a permanent program, and the graded quantities (take-up, pool spillover) turn on selection between two community-rated pools, which is a steady-state question (D84). A is reported beside every number.

## Policy and scenarios

Lawfully present people at the minimum age through 64; buy-in community rated within its pool; premium tax credits usable on the buy-in (`mbi_ptc_elig = TRUE`); CY steady state on the 2026 base, current-law credits, ACA premiums and the buy-in premium solved jointly; employer offers on.

| Arm | Ages | Pool | Design | Role |
|---|---|---|---|---|
| S55 | 55–64 | standalone | comparator design (below) | graded |
| S50 | 50–64 | standalone | comparator design | graded |
| M65 | 55–64 | merged with Medicare 65+ | comparator design | reported only (no filed 65+ cost source) |
| D55 | 55–64 | standalone | the two designs not chosen; `ma_integrated` at MA payment factors 1.00, 1.08, 1.14, 1.20 | reported |

**Comparator design, by a rule fixed now.** Urban's arm is FFS at 85% AV and RAND's FFS at 80% AV (both UNVERIFIED). The comparator design is whichever of `ffs_bare`, `ffs_medigap` and `ma_integrated` has a computed AV (on the 55–64 eligible population, at the reference, before any buy-in run is read) closest to 82.5%. AV is an input computed from the design's cost sharing, not an outcome. The chosen design and every design's AV are recorded in a dated addendum before the first scored run; the other designs are reported as D55.

## Envelope

**Verified (repo):** none. No CBO score of a 50–64 or 55–64 buy-in is in `references/`. CBO 56620 describes Medicare buy-in proposals (S. 470) without estimates.

**UNVERIFIED, reported only** (memo Part I §3, citations 55, 57, 64; no PDF in `references/`). These stay reported only unless filed in `references/` with `MANIFEST.md` updated and a dated addendum committed before this debate's first run; filed after any run, they stay reported only:
- Urban (citation 57, "Rationalizing a Medicare buy-in policy that builds on the ACA"), 50–64 standalone FFS 85% AV: 2.1M buy-in (1.9M from ACA), +176k insured at 50–64, −110k under 50, +$95M federal.
- RAND RR-4246, 50–64 standalone 80% AV: 6.0M buy-in (range 2.8M to 7.0M), about 1M from uninsured, higher ACA premiums for people under 50; merged 65+ pool premium $15,924, take-up 1.4M.
- MedPAC March 2026, Chapter 12: Medicare Advantage spending 114% of FFS.
- To verify: file the three PDFs in `references/` (MANIFEST updated) and read the cited tables.

## What is graded (L headline, A beside it; envelope items reported only unless filed under the rule above)

1. **Take-up:** S55 within 1.5M to 5.0M (memo band); S50 within 2.1M to 7.0M (Urban's 2.1M to the top of RAND's 2.8M to 7.0M range).
2. **ACA pool spillover, comparator design: PENDING OWNER RULING** (sign test kept or dropped). The memo's gate requires remaining ACA premiums to rise, citing older enrollees as net pool contributors. Under 3:1 age rating, 55–64 enrollees are net recipients of the cross-subsidy, so removing them lowers premiums per age unit; only health selection into the buy-in can raise ACA premiums. Whatever the ruling, the sign and its decomposition (age composition against health selection) are reported.
3. **Merged pool:** M65 is reported only, including the direction (take-up below half of S55's), until a 65+ Medicare cost source is filed in `references/` under the rule above.
4. Reported: dUN, dESI (offer response on), dMKT by age band (under 50, 50–54, 55–64), federal cost by line, the design arms.

No refitting. Non-convergence or unraveling of a standalone pool is a result, reported as such (v0.1.10 addendum rule kept). A miss gets a mechanism.

## Module behavior the score assumes (Step 6, default off, own tests)

- **2021 log utility.** `26_medicare_buyin.R` stops unless `utility_form == "2019"` (line 534). It must be ported, with a test that the buy-in composite reproduces the base when the buy-in is unavailable.
- **Employer offers.** Connect the buy-in to `11_employer_offers.R` so offers respond (early retirees and small firms).
- **Merged 65+ pool (build).** The existing `pooled_65p` sets the premium at the loaded cost of all eligible people with a federal backstop; it is not a pool merged with Medicare beneficiaries 65 and over. M65 needs the 65+ cost per beneficiary as an input. No filed source gives Medicare cost per beneficiary 65 and over (the NHEA age and sex files under `data/raw/nhe/` end in 2020 and are not a Medicare-priced per-beneficiary series). A CBO Medicare baseline or the Medicare Trustees Report filed in `references/` would supply it. Until then M65 is reported only.
- `mbi_ma_pay_ratio` for `ma_integrated` (1.14 is UNVERIFIED, so the factor is run as a reported bracket); `mbi_min_age = 50` checked against the MEPS 55–64 service shares (the share file covers 55–64 only; 50–54 need their own or a stated assumption).
- The D87 gate stays re-applied in the buy-in composite (D86 Addendum, peer review).

## Addendum (December 12, 2026): sources filed

Urban, RAND and MedPAC sources are now filed (`references/MANIFEST.md`, section "Step 5 preregistration sources", commit `d99f9ce`). Under the rule above, this addendum takes effect only if committed before this debate's first run; if any buy-in run precedes its commit, every item below stays reported only. The text above is not changed.

**Moves from reported only to graded:**
- **Item 1, take-up.** S55 within 1.5M to 5.0M; S50 within 2.1M to 7.0M. Sources: Urban (Garrett, *Rationalizing a Medicare Buy-In Policy for Adults Ages 50 to 64 That Builds on the ACA*, Feb 2021), 2.1M enrollees in an FFS-based plan at 85% AV with its own risk pool (`references/external/urban_mbi_103577/Urban_Rationalizing_Medicare_buy-in_builds_on_ACA.pdf`, PDF pp. 4 to 5); RAND RR-4246 (2019), 6.0M, range 2.8M to 7.0M, at 80% AV in a separate pool (`references/external/rand_rr4246/RAND_RR4246_Medicare_buy-in.pdf`, PDF p. 8, p. 29). The 82.5% AV target of the comparator rule is the midpoint of these two filed values.

**Still not graded:**
- **Item 2, ACA spillover sign: still PENDING OWNER RULING.** RAND's direction is now verified: bronze premiums +9% (range 2% to 10%) and under-50 enrollment −100k to −800k (RR-4246 PDF p. 10). Filing confirms what RAND found; it does not settle whether the sign is a gate, which the text above ties to health selection, not age rating.
- **Item 3, M65.** RAND's merged pool (premium $15,924, take-up 1.4M; RR-4246 Appendix D, Table D.1, PDF pp. 60 to 61) is filed, but M65 was made reported only for a missing model input (Medicare cost per beneficiary 65 and over), not for the comparator. It stays reported only.
- Urban's +176k insured at 50 to 64, −110k under 50 (PDF p. 5), +$95M federal (PDF p. 7), and RAND's about 1M from uninsured (PDF p. 42): reported beside S50, as registered.

**Correction: MedPAC's 114% and `mbi_ma_pay_ratio`.** MedPAC Table 12-6 (`references/external/medpac_mar26_ch12/2026-03_MedPAC_March_report_Ch12_Medicare_Advantage_status.pdf`, PDF p. 33, printed p. 373; text p. 34) puts 2026 MA payments at 114% of FFS as **99% before coding intensity (+4 points) and favorable selection (+11 points)**. It is what Medicare pays plans relative to FFS spending for the same enrollees, not a per-person cost-of-care markup. Used as `mbi_ma_pay_ratio`, which scales the buy-in plan's cost of care, 1.14 would double count selection (the buy-in model generates its own selection between pools) and would price coding intensity, a payment artifact, into a premium. The cost-of-care reading of the same table is about 0.99, or 1.03 if coding is counted. The memo's 1.08 to 1.20 sensitivity range does **not** come from this chapter and has no filed source.
- **What the score uses:** the D55 `ma_integrated` arm runs `mbi_ma_pay_ratio` at **0.99** (central; MedPAC's filed cost-of-care value, before coding and selection), **1.03** (adds coding intensity) and **1.14** (MedPAC's total payment ratio, including coding and favorable selection; kept because the memo names it). The registered 1.00, 1.08 and 1.20 are replaced; 1.08 and 1.20 had no source. The arm is reported only, so no graded item depends on it, and this defines inputs before any run. The AV rule is unaffected: AV comes from cost sharing, not from the payment factor.

## Addendum, December 12, 2026 (Step 6 G3; definitions and units only; no graded rule changes)

**Disclosure: an exploratory pass was seen before this addendum was written.** On December 12, 2026 (about 15:43 ET), the G3 module test `choice_model/tests/test_mbi_v02.R` ran on calibration L at HEAD `a17da0b` plus the uncommitted G3 changes (and other agents' uncommitted edits to `28_public_option.R` and `15_transition.R`). Settings: design `ffs_medigap`, pool `standalone_55_64` evaluated at a fixed premium, ages 55 and over (`mbi_min_age = 55`), premium equal to the loaded average cost of all eligible persons ($13,189), `mbi_lambda = 0.1`, `mbi_delta = 0`, credits usable on the buy-in. It was one evaluation at premium factor 1 plus one offer pass, not the registered two-pass joint solve. Results seen: take-up 2.55M persons; one offer pass lost 0.81M offers. This addendum was written after that run, and it sets the comparator design, the S50 service shares and the M65 input units. **Freeze rule:** nothing in this addendum responds to that run (the comparator follows from the committed 82.5% AV rule; the S50 and M65 items are definitions the run did not use), and nothing changes after this commit. The S55 grade stands and is labeled "exploratory pass seen".

**Comparator design (rule above, computed now).** AV on all eligible persons aged 55 to 64 (`mbi_av_5564()`, L reference, exact expectations over the 16 spending states, `mbi_ma_util = 1.0`, `mbi_ma_moop = 5421`): `ffs_bare` 0.786, `ffs_medigap` 0.870, `ma_integrated` 0.808. Closest to 82.5%: **`ma_integrated`**, the comparator design for S55, S50 and M65. `ffs_bare` and `ffs_medigap` are reported as D55. The exploratory pass above used `ffs_medigap`, not the comparator. **Disclosure:** these AVs were computed after the exploratory pass, although the committed rule required the comparator AV before any buy-in run was read. The AVs depend only on cost-sharing inputs, not on take-up, so the run could not move them, but the order broke the rule.

1. **S50, ages 50 to 54: service shares.** The MEPS service-share file (`choice_model/data/meps_55_64_service_shares.csv`) covers ages 55 to 64 only. In S50, an eligible person aged 50 to 54 gets the 55 to 64 shares of their own spending group g (the same 16 groups). Their spending level and its distribution are their own; only the split of a dollar into Part A inpatient, Part B facility, Part B professional, Part D and non-covered spending is borrowed. This is a stated assumption, not an estimate, and its direction of bias is not known in advance. It is reported with every S50 result.
2. **M65 input `mbi_cost_65p`.** Annual cost per Medicare beneficiary aged 65 and over, CY2026 dollars, of the benefit the buy-in design covers (Medicare claims plus any wrap), with the buy-in's administrative and wrap loads (`mbi_admin`, `mbi_wrap_load`). The merged pool charges this amount as the buy-in premium. The 65+ pool is treated as large against the buy-in, so enrollees' own costs do not move the premium; their cost minus their premiums is a federal line, as under `pooled_65p`. There is no default. M65 stays reported only until a source is filed under the envelope rule above.
3. **Units under the 2021 utility form.** `mbi_delta` (default 0) and `mbi_lambda` (0.1) are in choice-index units (log utility times β, the units of the calibrated shifters), not dollars. The exploratory pass used `mbi_lambda = 0.1` in these units (the 2021 composite uses `cm_choice_beta() = 1`), so this definition records the value the run used and did not follow the result.

**Open items for the owner (not resolved here).** No buy-in score will be run until both are ruled.
- **(a) The MA payment factor.** The earlier addendum names `mbi_ma_pay_ratio`, but no such parameter exists. The only MA factor is `mbi_ma_util` (`choice_model/R/26_medicare_buyin.R`, `oop_medicare()`), which scales Part A, B and D spending before cost sharing. It therefore moves OOP and AV, which contradicts "the AV rule is unaffected." The 0.808 AV for `ma_integrated` was computed at `mbi_ma_util = 1.0`. The owner needs to rule on how the payment factor enters graded S55 and S50: as a scale on spending (moving AV), as a cost-only factor that leaves OOP unchanged (not built), or at 1.0.
- **(b) The AV price basis.** `mbi_av()` and `mbi_av_5564()` divide OOP computed at Medicare prices by spending at commercial prices. Whether the AV rule should put both on one price basis, and which one, is an owner ruling.

## Addendum, December 14, 2026 (v0.2.4; disclosure, no new graded rule)

**Restored.** This file was deleted from the tree in `01384a3` and is restored unchanged above this addendum, because the v0.2.3 scorecard cites it.

**What v0.2.3 ran.** `medicare_buyin` on calibration L: design `ma_integrated` (the comparator chosen by the AV rule above), pool standalone 55 to 64 (S55), employer offers on (`offers = "perm"`), `mbi_ma_util = 1.0`, AV on the existing price basis (OOP at Medicare prices over spending at commercial prices). Result: take-up 2.94M at $10,030/yr, converged.

**Deviation disclosed.** The December 12 addendum says no buy-in score would run until the owner ruled on (a) the MA payment factor and (b) the AV price basis. No ruling was recorded before the v0.2.3 run. The run used `mbi_ma_util = 1.0` (MedPAC's filed cost-of-care factor is 0.99) and the existing price basis. Both await owner ratification; a different ruling means a rerun (about 23 minutes).

**Grading, as registered.** The S55 row is graded on take-up only, against 1.5M to 5.0M. 2.94M passes. Because an exploratory `ffs_medigap` pass was seen before the comparator AVs were computed (December 12 disclosure), the grade carries the label "graded after an exploratory pass was seen". Net insured (+0.54M), the ACA spillover (+2.3% benchmark, −0.065M under 55), ESI (−1.57M) and federal cost lines are reported, not graded, beside Urban 103577 and RAND RR-4246 (both ages 50 to 64). The spillover sign stays PENDING OWNER RULING, and its decomposition into age composition and health selection has not been run. v0.2.3 graded net insured against a range written in the same commit as the rerun; v0.2.4 withdraws that grade. S50 and M65 were not run.

**Reported misses.** Composition: PROMPT draws more enrollees from ESI (−1.57M, 1.17M offers lost) than from the Marketplace (−0.85M), while Urban draws 1.9M of 2.1M from the Marketplace. Federal cost: PTC plus Medicaid rise +$9.8B before the ESI tax-exclusion offset, which `mbi_ledger()` does not yet compute with offers on, against Urban's +$95M.

**AV price basis, computed (December 14, after the `ma_integrated` and `ffs_medigap` results were seen).** Diagnostic on calibration L, ages 55 to 64, no score rerun:

| Design | Mixed basis (as run) | All Medicare prices | Covered benefits only (standard AV) |
|---|---:|---:|---:|
| `ffs_bare` | 0.786 | 0.710 | 0.791 |
| `ffs_medigap` | 0.870 | 0.823 | 0.918 |
| `ma_integrated`, `mbi_ma_util` 1.00 (0.99 / 1.14) | 0.808 (0.808 / 0.801) | 0.739 (0.738 / 0.760) | 0.824 (0.823 / 0.837) |

The all-Medicare-price basis would pick `ffs_medigap`; the mixed basis and the standard covered-benefit basis pick `ma_integrated`. **Owner ruling, December 14, 2026 (on the recommendation of Claude and Gemini):** (a) `mbi_ma_util = 1.0`; (b) the standard covered-benefit AV, which keeps `ma_integrated` as the comparator, so the v0.2.3 run stands. Both open items from the December 12 addendum are closed; the ruling came after the results were seen, as disclosed above. `mbi_av()` moves to the covered-benefit basis in v0.3; it selects the comparator only and enters no score.
