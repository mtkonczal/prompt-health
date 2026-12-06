# Session 15b, task t7d: the outside-marketplace (plus BHP) sign in projection years

Analysis only. No default and no shared model code changed. Under-65, millions, change since 2026 unless stated. Established = read from a file or computed in a run this task; conjecture is marked.

## 1. What I did and why
Goal: explain why the model's outside-marketplace group falls about 1.2M by 2036 in every projection variant while CBO's rises, check CBO's derived path, and propose the cheapest defensible fix.
Approach: (1) recompute CBO's path from the published tables and read what the CBO documents in `references/` say; (2) one R process with two 2036 drift evaluations broken down by unit (credit status, FPL, age, kind); (3) one aligned run with an OFF constant added (`HISIM_PROJ_ALIGN=MCD,MKT,OFF`, years 2027, 2030, 2036); (4) reuse t5's existing `mcdonly` / `mktonly` / `allalign` runs for the "with and without marketplace constant" question (they already contain it, so no new run was needed).

## 2. CBO's path (check of `proj_cbo_baseline`)
Source: Table A-2 of 62539 (`targets/coverage_targets_long.csv`, edition 62539, `preferred`), identical to Table 1 of the Feb 2026 PDF 51298 for these rows (both printed, same values 2025-2036).

| All ages, M | 2025 | 2026 | 2027 | 2028 | 2030 | 2033 | 2036 |
|---|---|---|---|---|---|---|---|
| Marketplace total | 22.43 | 16.89 | 13.08 | 12.46 | 13.27 | 14.50 | 14.95 |
| Purchased outside ACA marketplaces | 2.97 | 3.12 | 3.80 | 3.96 | 4.23 | 4.48 | 4.57 |
| Basic Health Program (BHP) | 1.82 | 0.97 | 0.97 | 0.98 | 0.98 | 1.00 | 1.01 |
| Outside + BHP | 4.80 | 4.09 | 4.77 | 4.94 | 5.21 | 5.48 | 5.57 |
| Change in outside + BHP since 2026 | | 0 | +0.68 | +0.85 | +1.12 | +1.39 | +1.48 |

Derived under-65 path in the code (all-ages nongroup + BHP minus interpolated 65+ nongroup + BHP, minus 0.982 x marketplace): +0.61 (2027), +0.76, +0.89, +1.04 (2030), +1.17 (2032), +1.40 (2036). **Check: the derivation is sound.** It differs from the direct all-ages line (outside + BHP) by 0.04 to 0.08M a year, because 65+ nongroup + BHP is only 0.27M (2026) to 0.31M (2036). The published "outside marketplaces" row is itself all ages; CBO publishes no under-65 split of it except nongroup + BHP in Figure 7 (20.72M in 2026, 20.21M in 2036 under 65).
Two flags on the target (neither changes the sign):
- **Level mismatch, not a change mismatch.** The code's CBO OFF includes BHP (4.13M under 65 in 2026). The model's OFF in 2026 is 3.14M, which equals CBO's outside-only 3.12M: BHP enrollees report as Medicaid or marketplace in the CPS and cannot be separated (`base_file/R/02_coverage.R` header, `base_file/README.md` table "3.12 + 0.97 BHP"). The comparison uses changes since 2026, and BHP moves only +0.04M over 2026-2036, so the target is effectively CBO's outside-marketplace line (+0.68 to +1.45M). Treat the "+BHP" label as cosmetic.
- 0.982 x marketplace implies 0.30M of marketplace at 65+ in 2026, more than CBO's whole 65+ nongroup + BHP (0.265M). Immaterial (0.04M order).

### What the CBO documents say about the line and its drivers (only what is in the files)
- BHP: 1.8M (2025) to 1.0M (2026), then flat at 1.0M (Table A-2, 62539 and 51298). Footnote: only DC, MN, NY and OR operate BHPs; 62539 lists New York as a BHP state, while the Feb 2026 documents (51298, 62380) say "New York's Essential Plan ... funded through a section 1332 waiver ... anticipated to transition to the Basic Health Program in 2026" and that estimates include it. So the NY transition is in CBO's baseline, and the 2025 to 2026 drop of 0.8M occurs at that transition. **The documents do not give the reason for the drop** (I did not find a statement linking it to immigrant eligibility or to the waiver). It is a 2026 level step, not a 2026-2036 driver: BHP contributes +0.04M to the post-2026 change. MN and OR are named only as operating BHPs; no state-specific change is described.
- Marketplaces and BHP enrollment: "17.9 million in 2026 and 16.0 million in 2036" (62539, p. 15). Declines reflect "the implementation of provisions of the 2025 reconciliation act and the expiration of the expanded premium tax credit"; partly offset by a rise in marketplace enrollment after CHIP authorized funding expires (CHIP falls 7.3M to 3.1M, Table A-2; "starting in 2029 ... shifting people into the marketplaces", p. 15).
- P.L. 119-21 provisions listed for the marketplaces and BHP (p. 14): removal of premium tax credit eligibility for certain immigrants with income below the FPL and several other groups of immigrants; effective elimination of the income-based special enrollment period (at or below 150% FPL); enrollment process modifications and limits on credits without a tax return. The June 2025 Marketplace final rule reduces enrollment "about equally in all years". "CBO expects their effects on enrollment to be concentrated in the marketplaces" (timeline, p. 14); phased in through 2028.
- **Established gap:** no CBO document in `references/` discusses the outside-marketplace line separately, says why it rises (3.1M to 4.6M), or says whether the immigrant and SEP provisions or the end of enhanced credits move people into or out of it. Appendix B says nongroup coverage "is projected using a combination of data from CMS's Marketplace Open Enrollment Period Public Use Files and ... EDGE", with HISIM2 used for other coverage and uninsured. The outside line is 3.0-4.6M of 20M, and the text is silent. Any explanation (unsubsidized people above 400% FPL after the enhanced credit ends, CHIP shifts, 2026 transition) is **conjecture**. What the table does show: outside rises +0.7M in 2027 exactly when the marketplace falls -3.8M and +0.17M more in 2028 (marketplace -0.6M); then it rises with the marketplace's recovery (2029-2036 marketplace +2.5M, outside +0.6M). Outside and marketplace move together after 2028; in 2027 they move opposite.
- 2025 to 2026 (end of enhanced credits): marketplace -5.5M, outside +0.15M, BHP -0.85M, nongroup total -5.4M. So the end of enhanced credits did not push the outside line up by much in that step.

## 3. The model's side (established, from the drift run, 2036 vs 2026)
Run: `choice_model/analysis/t7d_who_leaves_outside.R`, drift (no alignment constants), baseline, premium loop at the 2026 loading. Modeled people only (3.01M outside; held-constant outside adds ~0.13M, total 3.14M). Output `choice_model/output/s15_t7d_who_leaves.csv`.

| 2036 vs 2026, modeled | Outside | Marketplace | Uninsured | Employer | Medicaid | Benchmark factor |
|---|---|---|---|---|---|---|
| Drift, full (pop, price r, income k) | -1.33 | -3.35 | +5.09 | -1.34 | -1.31 | 1.075 |
| Drift, population + price only (k = 1) | -1.22 | -1.69 | +4.20 | -2.34 | -1.20 | 1.036 |

(r_2036 = H/I = 1.098: premiums rise 9.8% faster than income, CBO's premium growth model; applicable percentages indexed a_2036 = 1.11; FPL ratios scaled by k_2036 = 1.163.) Price (r, a) accounts for 92% of the full drift (-1.22 of -1.33); the income index k adds -0.11M; population reweighting is about zero (session 12: +0.06M).

Who leaves (full drift; loss of the 2026 outside base of 3.01M, share in parentheses):
- **Credit status.** Outside holders with a credit in both years: base 0.04M. Nearly everyone outside is unsubsidized ("no credit", base 2.91M, change -1.36M, 47%). The O4 dominance rule (outside unavailable to a unit that can buy on the exchange with a positive credit) means subsidized units have almost no outside coverage; units that lose a credit by 2036 gain 0.10M outside (FPL 250-400, from k), 0.05M gained-credit units lose it. So **the whole loss is among the unsubsidized**; credit changes net roughly zero.
- **Income.** FPL above 400%: base 1.77M (59% of the group), change -0.71M (-40%); 250-400%: -0.14M (-32%); 138-250%: -0.22M (-58%); at or below 138%: -0.26M (-64%). 53% of the loss is above 400% FPL. This group has the lowest take-up and the highest premium burden in 2026 income units.
- **Age.** Age 51 and over: base 1.03M, -0.33M (-32%); 31-50: base 1.12M, -0.57M (-51%); 30 and under: base 0.86M, -0.43M (-50%). **Aged people are not the leavers.** The older cells lose proportionally less (reason not decomposed).
- **Kind.** Families (HIU level) -0.80M of 1.94M (-41%); singles -0.53M of 1.07M (-50%).
- **Destination.** In the drift run the nongroup group shrinks as a whole: marketplace -3.35M, uninsured +5.09M, employer -1.34M, Medicaid -1.31M (the last two partly the Medicaid and employer drifts). Unit-level destinations of the outside leavers are mixed by construction (logit: switchers move to uninsured first). Where outside falls, uninsured rises (+2.49M among the "no credit" stratum; +1.20M above 400% FPL), plus a +0.49M employer gain above 400% FPL (offers are taken as outside premiums rise). I did not split a single person's origin and destination (the model gives probabilities, not individual flows).
- **Marketplace constant vs none** (t5 runs, aligned mode, outside change 2036): both constants (`ref`) -1.22; Medicaid constant only (marketplace free to drift) -1.39; marketplace constant only (Medicaid free) -1.18; session 12 pure drift -1.57. So the marketplace constant changes the outside path by only 0.2M (and in the 2027-2028 transition by 0.45M: `ref` -0.69 vs MCD-only -0.24 in 2027). The outside decline is **not caused by the alignment constants**; it exists in pure drift and is price-driven.
- **O4 (off_dominance)**: relabeling effect is in the 2026 base (it sets the base outside level to 3.14M, near CBO's 3.12M) and keeps subsidized units out of outside coverage in projection years too. In the drift run it explains why credit holders do not contribute to the change (above). It does not drive the sign: since nearly all of the loss is among units with no credit in either year, it is a price response of unsubsidized buyers. Not separately run with `HISIM_OFF_DOMINANCE=0` (not needed to answer; **would** change the level and mechanics).
- **Premium loop.** The benchmark factor in 2036 is 1.075 (full drift, aligned `ref` 1.04, offalign 1.005 in 2036). The loop is anchored to the 2026 loading; its adverse-selection component adds to outside premiums only through the single risk pool (price). Removing the income index (k = 1) gives factor 1.036 and outside -1.22, so the loop itself is not the main driver; r is.
- **Sign in the 2026 base-year scenario** (PROGRESS_PLAN 7, 4d): under the current defaults (M4, O4 fixes) the model's S.3385 / 60437 outside effect is -0.23M / -0.19M against CBO -0.5M (right sign, 0.3M short); the earlier wrong sign (+0.18M, held-out 60437) was before O4. The sign problem now lives in the baseline path, not in the 2026 scenario.

**Why the model has the opposite sign (diagnosis):** in model units the unsubsidized outside buyer faces a gross premium that grows 9.8% faster than income (plus the loading) with beta fixed, so take-up falls, mostly above 400% FPL where credits are absent. CBO's outside line instead rises with the marketplace's recovery after 2028 and jumps in 2027 as the enhanced credits and 119-21 provisions remove subsidized people from the marketplace. The model has no mechanism that moves marketplace losers (people who lose a credit, are ineligible after the immigrant rule, or lose the SEP) into unsubsidized outside plans; in the aligned mode the MKT constant removes marketplace people but O4 and the logit send most of them to uninsured. Conjecture: part of CBO's rise is a switch from marketplace to off-marketplace for unsubsidized people (the CBO table shows unsubsidized marketplace falling only 3.5M to 2.8M while subsidized falls 13.4M to 10.3M); not verified in any document.

## 4. Proposed fix and what it implies
Cheapest defensible fix: **an OFF-aligned year constant, exactly like MCD and MKT**, `HISIM_PROJ_ALIGN=MCD,MKT,OFF`. No code change (the switch already accepts OFF). Flag it as a diagnostic: it forces the group to CBO's path, so outside coverage is then not a validation group and scores on outside coverage lose meaning; policy scores depend on the constant through the same mechanism as D18j (who a uniform shifter cut removes).

Run (baseline only; years 2027, 2030, 2036; 13 min wall under load): `choice_model/output/projection_aligned_s15_t7d_offalign.csv`.

| Change since 2026 | 2027 | 2030 | 2036 | CBO 2027 / 2030 / 2036 | `ref` (MCD,MKT) 2027 / 2030 / 2036 |
|---|---|---|---|---|---|
| Outside | +0.61 | +1.04 | +1.40 | +0.61 / +1.04 / +1.40 | -0.69 / -0.91 / -1.22 |
| Uninsured | +3.61 | +6.80 | +9.03 | 3.97 / 6.49 / 6.76 | 4.35 / 7.91 / 10.49 |
| Employer | +1.03 | +1.42 | +0.88 | 0.66 / 2.25 / 3.67 | 1.58 / 2.25 / 2.05 |
| Marketplace | -3.75 | -3.56 | -1.91 | aligned | aligned |
| Medicaid | -2.31 | -8.15 | -12.28 | aligned | aligned |

Computed from the CSV levels against the 2026 row of `projection_aligned_s15_t5_ref.csv` (ESI 162.33, UN 27.61); the 2036 constants are MCD -711, MKT +394 (the OFF constant is not recorded in the CSV or progress file, same open item as t5). Year constants for MCD and MKT stay close to `ref`'s (2036: -709, +357).
Implications (established from this run):
- **Uninsured improves** from +10.49M to +9.03M in 2036 (CBO +6.76M), still 2.3M above CBO, with 2027 0.4M below CBO and 2030 0.3M above. About 1.5M of the 2.6M added outside coverage comes out of the uninsured.
- **Employer gets worse** (+2.05M to +0.88M in 2036, CBO +3.67M): the other 1.2M of added outside coverage comes out of employer coverage (inferred, not decomposed: the raised OFF shifter pulls some workers with offers into outside plans). So the OFF constant alone trades a uninsured gain for an employer miss.
- t5's all-four-groups alignment gives uninsured +6.25M and employer +3.67M. The OFF constant must come with the ESI constant (or the t5 share path and employment reweight) to keep employer. **Conjecture, not run:** `MCD,MKT,OFF` plus `HISIM_ESI_SHARE_G` about 0.5-0.8% and `HISIM_EMP_REWEIGHT=1` (t5: employer +3.2M to +3.3M each alone) would land employer near CBO and uninsured near +7.5M to +8M; not run.
- Recommendation: do not make OFF alignment a default or a scoring baseline (it makes a fourth group fitted, and it hides that the model has no marketplace-to-outside switch). Offer `MCD,MKT,OFF` only as a labeled sensitivity next to `MCD,MKT,OFF,ESI` (t5 `allalign`). A structural fix (an exogenous "unsubsidized nongroup preference trend" or a marketplace-to-outside transition for people who lose credits and eligibility under 119-21) would change empirical meaning and is the owner's call. The cheap, narrower alternative is an OFF shifter that is a function of the 2027-2028 marketplace loss (CBO: outside +0.7M when marketplace -3.8M): not run, conjecture.

## 5. Runs (all `OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1`, project root)
| Run | Command | Start-end | Wall | Avoidable? |
|---|---|---|---|---|
| `t7d_who_leaves_outside.R` (first start) | `nohup ... &` inside a background call | 00:11-killed 00:19 | about 8 min | Yes. The wrapper returned immediately with an empty log, I started a second copy, and for about 7 minutes two of my R processes ran at once. This broke the one-process rule; I killed the first and used the second's output. |
| `t7d_who_leaves_outside.R` (kept) | `Rscript choice_model/analysis/t7d_who_leaves_outside.R` | 00:11-00:19 | 8 min under load (setup 5.5 min, two 2036 evaluations 1.1 and 1.1 min) | no |
| Aligned MCD,MKT,OFF, years 2027, 2030, 2036 | `HISIM_PROJ_ALIGN=MCD,MKT,OFF Rscript choice_model/run_projection.R aligned 2027,2030,2036 baseline s15_t7d_offalign` | 00:21-00:34 | 13 min (setup 152 s, machine at 8 load) | no |
Two drift evaluations and one aligned run in total; no other model runs. Each year of an aligned run is independent (constants start at 0 per year), so skipping years is safe.

## 6. Decisions, flags
- Chose to reuse t5's `mcdonly`/`mktonly` runs for the "with and without marketplace constant" split instead of new runs (they hold exactly that contrast).
- The CBO under-65 outside + BHP derivation is kept; the change since 2026 is what the model is compared to, so the BHP level mismatch is cosmetic (flagged, not changed).
- **Changes empirical meaning if adopted:** OFF alignment (diagnostic only; not adopted). Nothing else changed.

## 7. Files
Created: `choice_model/analysis/t7d_who_leaves_outside.R`; `choice_model/output/s15_t7d_who_leaves.csv` (strata, both runs), `s15_t7d_who_leaves.progress` (contains three "setup done" lines because of the duplicate start), `logs/s15_t7d_who_leaves.log`, `projection_aligned_s15_t7d_offalign.csv` and `.progress`, `logs/s15_t7d_offalign.log`, this report. Scratch copies of CBO PDF text were made in the scratchpad only.
Reproduce: `OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/t7d_who_leaves_outside.R`; `HISIM_PROJ_ALIGN=MCD,MKT,OFF OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/run_projection.R aligned 2027,2030,2036 baseline s15_t7d_offalign`.

## 8. Still open
- No CBO document explains the outside line; an explanation needs CBO staff or a different source (CMS effectuated enrollment, off-exchange data).
- The OFF constant is not recorded in the projection output; add `align_OFF`/`align_ESI` to `run_projection.R` rows (shared code, left for the lead).
- Conjectures not run: OFF + ESI share path + employment reweight; a marketplace-to-outside transition tied to 119-21 credit and eligibility losses; the `HISIM_OFF_DOMINANCE=0` counterfactual in the projection years.
- Scores of policies under OFF alignment were not run.
