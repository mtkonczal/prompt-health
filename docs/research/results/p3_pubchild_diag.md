# Pub-child diagnostic: where the +0.47M family-glitch Medicaid gain comes from (report)

ANALYSIS ONLY: no model code, default or switch changed. Branch `p3-pubchild-diag`. Expectations were committed first
(`p3_pubchild_diag_expectations.md`, 431c82f, with a disclosure of what I had seen: the `alt` table). Object: the t7c "fwd" run
(glitch-calibrated families, mode 1, static, families only, fix as policy), Medicaid change **+0.4712M** against CBO 58313 +0.1M, so the
overshoot is **0.3712M**.

Runs. (b) used the existing `s15_t7c_decomp_fwd.rds` (member table). The rds keeps only group sums of the HIU x alternative
probabilities, so for (a) and (c) I reran ONLY the fwd setup with `analysis/p3_pubchild_probs.R` (approved by the reviewer; Session 14 config through
`cm_params_from_config`, no model code change): 184 s wall, 2.94 GB RSS, one R process, started when no other R job was running. It reproduces
**+0.4712M** from the saved matrices, the same as the member table. Tables: `analysis/p3_pubchild_tables.R`, CSVs `p3_pubchild_*_2026-11-28.csv`.

## Headline

**89% of the Medicaid gain (0.421M of 0.471M) is the probability mass leaving ECD1/ECD2 for SM1, and it is a type-count artifact.** Cover code `D`
(a child on the employer plan with Medicaid secondary) is counted as 100% ESI and 0% MCD in the type counts (`fm_member_type`, 08:66), so a
dual-covered child who leaves ECD is tallied "ESI to Medicaid" although she is enrolled in Medicaid both before and after. Counting `D` children as
Medicaid (variant 1) removes **0.418M**, leaving **+0.053M** (CBO +0.1M). Splitting `D` 50/50, as `fm_alpha` does, removes 0.209M and
leaves +0.262M. The artifact explains **113%** of the overshoot (the corrected gain is 0.047M BELOW CBO's figure). This is accounting of persons, not a
change to any choice probability: the flows, the marketplace and employer effects are unchanged.

## (a) By source alternative (M persons; flows allocated pro rata within each HIU; sums to +0.4712M)

| Source (alternative the mass leaves) | Gain, model count (D = ESI) | Gain, D counted as Medicaid (genuine) | Artifact | Share of gain |
|---|---|---|---|---|
| **ECD1 / ECD2** | **+0.4214** | +0.00001 | **+0.4214** | **89.4%** |
| EF1 / EF2 | +0.0409 | +0.0409 | 0 | 8.7% |
| S1 / S2 / S12 | +0.0066 | +0.0066 | 0 | 1.4% |
| UN | +0.0062 | +0.0062 | 0 | 1.3% |
| SPO*, PUB, EPO*, mX, SMk | about 0 | about 0 | 0 | 0% |
| oB / oS / oG | -0.0037 | -0.0007 | -0.0030 | -0.8% |
| **Total** | **+0.4712** | **+0.0528** | **+0.4184** | |

By destination: 99% goes to the SM1 alternatives (worker on self-only ESI, the rest of the family on the marketplace with pub children on
Medicaid): +0.4739M model count, +0.0528M with `D` counted as Medicaid. The only ECD-sourced flow is to SM1x (+0.4211M). Probability mass moved
(HIU-weighted persons-equivalents): ECD1 -199k, EF1 -198k, S1 -448k, SPO1 -130k, UN -101k, SM1x +1.12M. The expected number of `D` children counted as ESI
in the type counts: 4.49M (ECD1) + 0.30M (ECD2) in the base, 4.07M + 0.30M in the scenario: the 0.42M fall is the artifact. S1 is the largest source of
probability mass but contributes almost no Medicaid (1.4%): its HIUs have few pub children.

## (b) Duals inside the observed-ESI group

All pub members, by observed adjusted coverage (M; `dMCD` is the member-level change in expected Medicaid persons):

| Observed (employer priority in `obs_type`) | Members | dMCD | Share of gain |
|---|---|---|---|
| Medicaid, no ESI | 42.81 | +0.248 | 52.7% |
| **Dual (ESI and Medicaid both reported)** | 5.24 | +0.174 | 36.9% |
| Uninsured | 3.12 | +0.049 | 10.3% |

In HIUs with a newly credit-eligible member (t7c's "newly affected" HIUs, which reproduces t7c's 0.82 / 0.61 / 0.13M): Medicaid-only 0.823M,
**dual 0.611M**, uninsured 0.129M. **The observed-ESI pub group is 100% duals**: every pub member with employer coverage after the base
file's Medicaid adjustment also has Medicaid (0.611M of 0.611M, all children). That is by construction of the base file (`base_file/R/09_medicaid_adjust.R`: imputed
Medicaid is added alongside employer coverage for eligible children, "dual coverage, common for children", CBO implying 4.7M more dual children);
there is no ESI-only pub child in the data to be "moved to Medicaid" at all. The +0.174M for the dual group is therefore entirely the artifact. The other
artifact mass, +0.248M among children observed on Medicaid only, is the model placing them partly in ECD (predicted ESI persons among observed-Medicaid
pub members: 4.13M of 42.8M): the 0.174 + 0.248 = 0.422M equals the gain from flows out of ECD (0.421M). The 0.049M among observed-uninsured children is
the only part with a take-up reading (uninsured to Medicaid), and it is small.

## (c) Base EF1, ECD1, EPO1 in two-parent HIUs with offer 1, a pub member and `split_ok` (1,532 HIUs, 3.56M HIU-equivalents)

| Alternative | Base probability | Scenario | Available |
|---|---|---|---|
| EF1 | 5.8% | 5.1% | 98.8% |
| **ECD1** | **37.9%** | 32.4% | 97.8% |
| EPO1 | 3.3% | 3.2% | 99.2% |
| SPO1 / SPO12 | 17.2% / 18.7% | 13.6% / 18.7% | |
| SM1x (scenario destination) | 4.5% | 15.7% | 85% |
| UN / PUB / mX / oX | 0.7 / 3.8 / 1.4 / 1.0% | | |

Observed alternative of these HIUs: EPO1 40%, EF1 35%, PUB 8%, SPO1 5%. One-head HIUs: EPO1 34.5%, SPO1 32.2%, ECD1 10%, EF1 0.4%.
**Pricing**: in two-parent HIUs with two or more non-pub members (3.37M of 3.56M HIU-equivalents) EF1, EPO1 and ECD1 have exactly the same employee price,
$5,469 on average (identical in 100%), so the tie the reviewer pointed to holds. It is not what moves the policy response: EF1 is 5.8% of the base mass, and
flows out of EF1/EF2 are 8.7% of the Medicaid gain. The relevant tie is **ECD1 versus EPO1**: a `D` child is in `isMD` in `fm_oop_moments` (pays the Medicaid
cost-sharing share, and is not in the plan's pooled spending), so ECD1 and EPO1 have the same price and the same out-of-pocket; they differ only in the child's type
label (ESI under ECD, MCD under EPO) and in the GNL nest shares. The model puts 38% of this group on ECD1 and 3% on EPO1 while the observed alternative is EPO1
for 40%: this implies (I did not print the shifters) that the calibrated ESI shifter exceeds the Medicaid shifter for these children, so the double-coverage alternative is "EPO plus a free ESI type bonus". By the HIU's dominant
base alternative, 89% of the gain (0.420M) comes from HIUs that are mostly on the employer family plan (EF or ECD), 11% (0.052M) from HIUs mostly on self-only (S/SPO), 0% from EPO HIUs.

## Share of the overshoot (0.3712M) each item explains (items overlap, do not add)

| Item | M | % of overshoot |
|---|---|---|
| Type-count artifact, `D` counted as Medicaid (variant 1) | 0.418 | **112.7%** |
| Type-count artifact, `D` split 50/50 (variant 2) | 0.209 | 56.4% |
| Gain from flows out of ECD1/ECD2 | 0.421 | 113.5% |
| Gain among duals (b) | 0.174 | 46.9% (a subset of the artifact) |
| Gain among pub members observed on Medicaid only (b) | 0.248 | 66.9% (the other subset: children the model puts on ECD) |
| Gain from flows out of EF1/EF2 | 0.041 | 11.0% |
| Gain from flows out of S*/SPO* | 0.007 | 1.8% |
| The EF1 = EPO1 pricing tie (descriptive) | not separable | EF1-sourced gain is 11.0% in total, an upper bound |

## Expectations versus results

| Expectation | Result | Verdict |
|---|---|---|
| S1/SPO1 sources 35-50% of the gain (I read the alt-level mass, not weighted by pub children) | 1.4% (+0.0% SPO) | **wrong**: S1 moves much mass but few pub children |
| EF1 sources 20-30% | 8.7% | wrong (lower) |
| ECD1 sources 20-30% | **89.4%** | **wrong (far higher)** |
| Artifact 0.08-0.20M (22-54% of overshoot), variant 2 about half | variant 1 **0.418M (113%)**, variant 2 0.209M (56%) | variant 2 in my range's upper end; variant 1 2x above |
| Duals 30-60% of the 0.61M observed-ESI group | **100%** | **wrong**; explained by the base-file imputation |
| Duals carry 50-70% of that group's +0.17M | 100% | wrong |
| Overlap of (b) with the artifact 70-100% | the dual gain 0.174M is a subset of the 0.418M artifact, 42% of it; the rest is Medicaid-only-observed children placed on ECD | partly |
| EF1 25-35%, ECD1 25-35%, EPO1 10-25%, EF1+ECD1 at least 2x EPO1 | EF1 5.8%, ECD1 37.9%, EPO1 3.3% (EF1+ECD1 = 13x EPO1) | ECD1 in range, EF1 and EPO1 far below |
| EF1 = EPO1 tie explains under 15% of the overshoot | EF1 sources 11%; ECD1 = EPO1 (not EF1 = EPO1) is the operative tie | consistent, mechanism clarified |
| Artifact plus duals 30-55% of overshoot; at least 0.15M unexplained | artifact explains all of it (113%); 0 unexplained after correction | **wrong** |

## What this means for the pub-child design (diagnosis, no change made)

1. **The overshoot is an accounting artifact, not a take-up mechanism.** The t7c reading ("pub children follow the family out of employer coverage with
   probability one", the premise of Option A in `p3_pubchild_design.md`) is not what produces the +0.47M. The children who "move from ESI to Medicaid" are
   duals already enrolled in Medicaid, tallied as ESI persons. Option A's `pi` would change behavior that the measurement artifact, not the behavior, creates.
2. **The corrected Medicaid gain is +0.053M** (variant 1), 0.047M below CBO's +0.1M, with the same probabilities; with `D` split 50/50 it is +0.262M. The right
   convention for *person counts* is that a `D` child is covered by both employer coverage and Medicaid, so she counts as Medicaid (as CBO's table counts
   people with multiple sources). A reporting change (a "Medicaid including dual" count beside the existing type counts), default off, would be bit-identical and
   would not move shifters, targets or probabilities. Whether shifters should also treat `D` as part Medicaid is a separate behavioral question
   (it changes the calibration) and is not answered here.
3. **The same artifact very likely sits in the enhanced-credit Medicaid change** (+0.50M in the refresh, flagged as the pub-child artifact): not decomposed here (that
   needs the same rerun for the enhanced-credit scenario).
4. **Why ECD dominates** (38% against EPO 3%): the two alternatives are identical in price and out-of-pocket and differ only in the child's type label;
   the probabilities imply an ESI shifter above the Medicaid shifter in these cells (shifters not printed). Whether ECD should carry a premium or a dual-coverage cost, or whether observed-Medicaid-only children belong on EPO
   (their observed alternative, 40% of this group), is a structural question for Phase 2/3, separate from the counting fix.
5. **Employer effects are untouched by the counting fix**: the 0.42M kids leave employer coverage in the model's choice (ESI persons -0.42M among duals) and that
   is real behavior of the model's choice structure; the diagnostic does not test whether it is plausible.

## Caveats

- Flow attribution is pro rata within HIU (unique, sums exactly); other allocation rules would change the source split but not the totals or the destination split.
- Variant 1 re-labels the type counts used for the *Medicaid persons measure* only (the saved `tcW`); shifters (`tcN`) and calibration are not re-run.
- "Observed" coverage is the adjusted CPS (cov_*_adj), which carries the base file's Medicaid imputation; the 100% dual finding is a property of that adjustment
  (documented in `base_file/R/09_medicaid_adjust.R`), not of the raw CPS.
- CBO's +0.1M (58313, July 2022 against the May 2022 baseline) is the comparator used by t7c; vintage caveats there apply.
- One family setup, one scenario: nothing here tests the fix under the other scenarios or the premium loop.

Files: `analysis/p3_pubchild_probs.R`, `analysis/p3_pubchild_tables.R`, `output/p3_pubchild_probs_fwd.rds` (H x 26 matrices, 25,956 x 26), `output/p3_pubchild_*_2026-11-28.csv`.
